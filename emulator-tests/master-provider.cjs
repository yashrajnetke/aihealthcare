const {test,before,after}=require('node:test');
const assert=require('node:assert/strict');
const {createRequire}=require('node:module');
const {resolve}=require('node:path');
const {projectId,requireLocalEmulator}=require('./guard.cjs');
const req=createRequire(resolve(__dirname,'../functions/package.json'));
const {initializeApp,deleteApp}=req('firebase-admin/app');
const {getFirestore}=req('firebase-admin/firestore');
let app,db,api;
const call=(name,uid,data={},verified=true)=>api[name].run({data,auth:uid?{uid,token:{email_verified:verified,auth_time:Math.floor(Date.now()/1000),firebase:{sign_in_second_factor:'totp'}}}:undefined});
const deny=(name,uid,data,code,verified=true)=>assert.rejects(async()=>call(name,uid,data,verified),e=>e.code===code);
before(async()=>{
  requireLocalEmulator();
  app=initializeApp({projectId},'plus-provider-test');
  db=getFirestore(app);
  api=require('../functions/master_provider')(db);
  for(const [id,role,org] of [['staffA','hospital','h1'],['staffB','hospital','h2'],['bankA','bloodBank','b1'],['bankB','bloodBank','b2']]){
    await db.collection('masterProviderMembersV1').doc(id).set({active:true,role,organizationId:org,duty:role==='hospital'?'bedManager':'stockManager',accessUntilMs:Date.now()+3600000,minAuthTime:0});
    await db.collection(role==='hospital'?'verifiedHospitalsV1':'verifiedBloodBanksV1').doc(org).set({active:true,verified:true});
  }
  await db.collection('hospitalBedSlotsV1').doc('bedA').set({hospitalId:'h1',state:'needsReview',type:'icu',updatedMs:Date.now()-1000});
  await db.collection('hospitalBedSlotsV1').doc('bedB').set({hospitalId:'h2',state:'reserved',type:'icu',updatedMs:Date.now()-1000});
});
after(async()=>{if(app){await db.terminate();await deleteApp(app);}});
test('organization-scoped authorization, stock concurrency and physical bed review',async()=>{
  await deny('getMasterProviderAccessV1',null,{},'permission-denied');
  await deny('getMasterProviderAccessV1','patient',{},'permission-denied');
  await deny('getMasterProviderAccessV1','bankA',{},'permission-denied',false);
  assert.deepEqual(await call('getMasterProviderAccessV1','bankA'),{role:'bloodBank',organizationId:'b1',duty:'stockManager'});
  const stock={group:'O+',component:'redCells',units:12,version:0,reviewed:true};
  await deny('updateMasterBloodStockV1','staffA',stock,'permission-denied');
  const results=await Promise.allSettled([call('updateMasterBloodStockV1','bankA',stock),call('updateMasterBloodStockV1','bankA',{...stock,units:13})]);
  assert.equal(results.filter(r=>r.status==='fulfilled').length,1);
  assert.equal(results.filter(r=>r.status==='rejected'&&r.reason.code==='failed-precondition').length,1);
  const rows=(await call('listMasterBloodStockV1','bankA')).stock;
  assert.equal(rows.length,1);
  assert.equal(rows[0].version,1);
  assert.equal((await call('listMasterBloodStockV1','bankB')).stock.length,0);
  await db.collection('masterProviderMembersV1').doc('bankA').update({active:false});
  await deny('listMasterBloodStockV1','bankA',{},'permission-denied');
  const beds=(await call('listMasterBedsV1','staffA')).beds;
  assert.deepEqual(beds.map(b=>b.id),['bedA']);
  const change={id:'bedA',state:'available',updatedMs:beds[0].updatedMs,reviewed:true};
  await deny('reviewMasterBedV1','staffB',change,'failed-precondition');
  assert.deepEqual(await call('reviewMasterBedV1','staffA',change),{state:'available'});
  await deny('reviewMasterBedV1','staffA',change,'failed-precondition');
  const reserved=(await call('listMasterBedsV1','staffB')).beds[0];
  await deny('reviewMasterBedV1','staffB',{id:reserved.id,state:'available',updatedMs:reserved.updatedMs,reviewed:true},'failed-precondition');
  const audit=(await db.collection('masterProviderAuditV1').get()).docs.map(d=>d.data());
  assert.equal(audit.length,2);
  assert.deepEqual(new Set(audit.map(x=>x.action)),new Set(['reportedStockUpdate','physicalBedReview']));
});

test('doctor invitation, independent review and explicit grant are all required',async()=>{
  const registration=require('../functions/plus_doctor_registration')(db);
  const invoke=(name,uid,data={},factor='totp')=>registration[name].run({data,auth:{uid,token:{email_verified:true,auth_time:Math.floor(Date.now()/1000),firebase:{sign_in_second_factor:factor}}}});
  const submit='submitPlusDoctorRegistrationV1', review='reviewPlusDoctorRegistrationV1';
  const data={council:'Test council',registrationNumber:'T-123',consent:true};
  await assert.rejects(()=>invoke(submit,'doctorA',data),e=>e.code==='permission-denied');
  await db.collection('plusDoctorInvitesV1').doc('doctorA').set({active:true,organizationId:'h1',expiresMs:Date.now()+60000});
  await assert.rejects(()=>invoke(submit,'doctorA',data,'phone'),e=>e.code==='permission-denied');
  assert.equal((await invoke(submit,'doctorA',data)).status,'pendingHospitalReview');
  await db.collection('masterProviderMembersV1').doc('doctorA').set({active:true,organizationId:'h1',role:'hospital',duty:'doctor',accessUntilMs:Date.now()+60000,minAuthTime:0});
  await deny('getMasterProviderAccessV1','doctorA',{},'permission-denied');
  const approval={subjectUid:'doctorA',decision:'approve',evidenceRef:'evidence1',validUntilMs:Date.now()+86400000};
  await assert.rejects(()=>invoke(review,'doctorA',approval),e=>e.code==='invalid-argument');
  await db.collection('plusCredentialReviewersV1').doc('reviewerA').set({active:true,role:'hospitalCredentialReviewer',organizationId:'h1',accessUntilMs:Date.now()+60000});
  await db.collection('plusCredentialReviewersV1').doc('reviewerB').set({active:true,role:'platformCredentialReviewer',accessUntilMs:Date.now()+60000});
  await assert.rejects(()=>invoke(review,'reviewerB',approval),e=>e.code==='permission-denied');
  assert.equal((await invoke(review,'reviewerA',approval)).status,'pendingPlatformReview');
  await deny('getMasterProviderAccessV1','doctorA',{},'permission-denied');
  await db.collection('plusCredentialReviewersV1').doc('reviewerA').update({role:'platformCredentialReviewer'});
  await assert.rejects(()=>invoke(review,'reviewerA',approval),e=>e.code==='permission-denied');
  assert.equal((await invoke(review,'reviewerB',approval)).status,'approved');
  assert.equal((await call('getMasterProviderAccessV1','doctorA')).duty,'doctor');
  await deny('listMasterBedsV1','doctorA',{},'permission-denied');
  await db.collection('plusDoctorCredentialsV1').doc('doctorA').update({status:'revoked'});
  await deny('getMasterProviderAccessV1','doctorA',{},'permission-denied');
});

test('patient-to-Plus appointment field mapping and return status in shared database',async()=>{
  const appointments=require('../functions/appointments')(db);
  const patient='syncPatient', doctor='syncDoctor', other='syncOther', org='syncHospital', slotId='syncSlot';
  const now=Date.now(), startMs=now+3600000;
  await db.collection('verifiedHospitalsV1').doc(org).set({active:true,verified:true});
  await db.collection('masterProviderMembersV1').doc(doctor).set({active:true,role:'hospital',duty:'doctor',organizationId:org,accessUntilMs:now+3600000,minAuthTime:0});
  await db.collection('plusDoctorCredentialsV1').doc(doctor).set({status:'approved',organizationId:org,hospitalReviewer:'reviewer1',platformReviewer:'reviewer2',validUntilMs:now+3600000});
  for(const uid of [doctor,other])await db.collection('appointmentProvidersV1').doc(uid).set({active:true});
  await db.collection('appointmentSlotsV1').doc(slotId).set({providerUid:doctor,providerName:'Synthetic doctor',facility:'Synthetic hospital',cityKey:'test city',startMs,state:'available'});
  const invoke=(name,uid,data={})=>appointments[name].run({data,auth:{uid,token:{email_verified:true,auth_time:Math.floor(Date.now()/1000),firebase:{sign_in_second_factor:'totp'}}}});
  const offered=(await invoke('listAppointmentSlotsV1',patient,{city:'Test City'})).slots;
  assert.ok(offered.some(row=>row.id===slotId));
  const requested=await invoke('requestAppointmentV1',patient,{slotId,consent:true});
  assert.equal(requested.state,'requested');
  const id=requested.id;
  assert.equal((await call('getMasterProviderAccessV1',doctor)).duty,'doctor');
  const expected={id,providerName:'Synthetic doctor',facility:'Synthetic hospital',city:'test city',startMs,state:'requested'};
  assert.deepEqual((await invoke('listAppointmentsV1',doctor,{providerView:true})).appointments.find(r=>r.id===id),expected);
  assert.deepEqual((await invoke('listAppointmentsV1',patient)).appointments.find(r=>r.id===id),expected);
  assert.ok(!(await invoke('listAppointmentsV1',other,{providerView:true})).appointments.some(r=>r.id===id));
  await assert.rejects(()=>invoke('updateAppointmentV1',other,{id,action:'confirm'}));
  assert.equal((await invoke('updateAppointmentV1',doctor,{id,action:'confirm'})).state,'confirmed');
  assert.deepEqual((await invoke('listAppointmentsV1',patient)).appointments.find(r=>r.id===id),{...expected,state:'confirmed'});
  for(const uid of [patient,doctor]){
    const events=(await invoke('listAppointmentInboxV1',uid)).events;
    assert.ok(events.some(e=>e.state==='requested'));
    assert.ok(events.some(e=>e.state==='confirmed'));
  }
});
