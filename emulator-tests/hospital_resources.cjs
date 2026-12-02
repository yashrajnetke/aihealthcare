const {test,before,after} = require('node:test');
const assert = require('node:assert/strict');
const {createRequire} = require('node:module');
const {resolve} = require('node:path');
const {projectId,requireLocalEmulator} = require('./guard.cjs');
const req = createRequire(resolve(__dirname,'../functions/package.json'));
const {initializeApp,deleteApp} = req('firebase-admin/app');
const {getFirestore} = req('firebase-admin/firestore');
let app,db,api;
const call=(name,uid,data={},verified=true)=>api[name].run({data,auth:uid?{uid,token:{email_verified:verified}}:undefined});
const denies=(name,uid,data,code,verified=true)=>assert.rejects(async()=>call(name,uid,data,verified),err=>err.code===code);
const counts={generalBeds:5,icuBeds:0,ventilators:2};
const publish={facilityId:'resource_facility_1',counts,attest:true};
before(async()=>{
  requireLocalEmulator();
  app=initializeApp({projectId},'resource-integration');
  db=getFirestore(app);
  api=require('../functions/hospital_resources')(db);
  const facilities=db.collection('hospitalResourceFacilitiesV1');
  await facilities.doc('resource_facility_1').set({active:true,name:'Test facility one',cityKey:'resource test city'});
  await facilities.doc('resource_facility_2').set({active:true,name:'Test facility two',cityKey:'resource test city'});
  await db.collection('hospitalResourceStaffV1').doc('resource_staff').set({active:true,facilityId:'resource_facility_1'});
  await db.collection('hospitalResourceReportsV1').doc('resource_facility_2').set({
    cityKey:'resource test city',counts,reportedAtMs:Date.now()-31*60000
  });
});
after(async()=>{if(app){await db.terminate();await deleteApp(app);}});
test('only assigned staff may publish; patients see fresh active reports and zero counts',async()=>{
  await denies('listHospitalResourcesV1',null,{city:'resource test city'},'permission-denied');
  await denies('listHospitalResourcesV1','resource_patient',{city:'resource test city'},'permission-denied',false);
  await denies('getHospitalResourceAssignmentV1','resource_patient',{},'permission-denied');
  assert.equal((await call('getHospitalResourceAssignmentV1','resource_staff')).facilityId,'resource_facility_1');
  await denies('publishHospitalResourcesV1','resource_patient',publish,'permission-denied');
  await denies('publishHospitalResourcesV1','resource_staff',{...publish,facilityId:'resource_facility_2'},'permission-denied');
  await denies('publishHospitalResourcesV1','resource_staff',{...publish,attest:false},'invalid-argument');
  assert.equal((await call('listHospitalResourcesV1','resource_patient',{city:'resource test city'})).reports.length,0);
  const accepted=await call('publishHospitalResourcesV1','resource_staff',publish);
  assert.equal(accepted.report.icuBeds,0);
  await denies('publishHospitalResourcesV1','resource_staff',publish,'resource-exhausted');
  const found=await call('listHospitalResourcesV1','resource_patient',{city:'Resource Test City'});
  assert.deepEqual(found.reports.map(r=>r.facilityId),['resource_facility_1']);
  assert.equal(found.reports[0].icuBeds,0);
  assert.equal(found.reports[0].staffUid,undefined);
  await db.collection('hospitalResourceFacilitiesV1').doc('resource_facility_1').update({active:false});
  assert.equal((await call('listHospitalResourcesV1','resource_patient',{city:'resource test city'})).reports.length,0);
  await denies('publishHospitalResourcesV1','resource_staff',publish,'permission-denied');
});
