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
  const queue='listPlusCredentialReviewQueueV1';
  await db.collection('plusCredentialReviewersV1').doc('reviewerOther').set({active:true,role:'hospitalCredentialReviewer',organizationId:'h2',accessUntilMs:Date.now()+60000});
  assert.equal((await invoke(queue,'reviewerA')).requests.find(r=>r.subjectUid==='doctorA').registrationNumber,'T-123');
  assert.ok(!(await invoke(queue,'reviewerOther')).requests.some(r=>r.subjectUid==='doctorA'));
  assert.ok(!(await invoke(queue,'reviewerB')).requests.some(r=>r.subjectUid==='doctorA'));
  await assert.rejects(()=>invoke(queue,'doctorA'),e=>e.code==='permission-denied');
  await assert.rejects(()=>invoke(queue,'reviewerA',{},'phone'),e=>e.code==='permission-denied');
  await assert.rejects(()=>invoke(review,'reviewerB',approval),e=>e.code==='permission-denied');
  assert.equal((await invoke(review,'reviewerA',approval)).status,'pendingPlatformReview');
  await deny('getMasterProviderAccessV1','doctorA',{},'permission-denied');
  await db.collection('plusCredentialReviewersV1').doc('reviewerA').update({role:'platformCredentialReviewer'});
  assert.ok(!(await invoke(queue,'reviewerA')).requests.some(r=>r.subjectUid==='doctorA'));
  assert.ok((await invoke(queue,'reviewerB')).requests.some(r=>r.subjectUid==='doctorA'));
  await assert.rejects(()=>invoke(review,'reviewerA',approval),e=>e.code==='permission-denied');
  assert.equal((await invoke(review,'reviewerB',approval)).status,'approved');
  assert.ok(!(await invoke(queue,'reviewerB')).requests.some(r=>r.subjectUid==='doctorA'));
  await db.collection('plusCredentialReviewersV1').doc('reviewerB').update({active:false});
  await assert.rejects(()=>invoke(queue,'reviewerB'),e=>e.code==='permission-denied');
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

test('patient hospital request reaches assigned Plus staff; reservation and admission round-trip',async()=>{
  const api=require('../functions/hospital_beds')(db);
  const hospitalId='syncBedHospital',staffId='syncBedStaff',patientId='syncBedPatient',otherId='syncBedOther',bedId='syncBed01';
  const now=Date.now();
  await db.collection('verifiedHospitalsV1').doc(hospitalId).set({active:true,verified:true,name:'Synthetic bed hospital',cityKey:'sync test city',phone:'0000000000'});
  await db.collection('hospitalBedSlotsV1').doc(bedId).set({hospitalId,type:'general',state:'available',updatedMs:now});
  await db.collection('hospitalBedStaffV1').doc(staffId).set({active:true,hospitalId});
  await db.collection('masterProviderMembersV1').doc(staffId).set({active:true,role:'hospital',duty:'bedManager',organizationId:hospitalId,accessUntilMs:now+3600000,minAuthTime:0});
  const invoke=(name,uid,data={},factor='totp')=>api[name].run({data,auth:{uid,token:{email_verified:true,auth_time:Math.floor(Date.now()/1000),firebase:{sign_in_second_factor:factor}}}});
  const offers=await invoke('listHospitalBedOffersV1',patientId,{city:'sync test city',type:'general'});
  assert.ok(offers.hospitals.some(r=>r.hospitalId===hospitalId&&r.availability==='reportedAvailable'));
  const request=await invoke('requestHospitalBedV1',patientId,{hospitalId,type:'general',token:'syncBedRequestToken123456789',consent:true});
  assert.equal(request.state,'requested');
  const id=request.id;
  assert.deepEqual((await invoke('listAssignedHospitalBedRequestsV1',staffId)).requests.find(r=>r.id===id),request);
  await assert.rejects(()=>invoke('listAssignedHospitalBedRequestsV1',staffId,{},'phone'),e=>e.code==='permission-denied');
  await assert.rejects(()=>invoke('listAssignedHospitalBedRequestsV1',otherId),e=>e.code==='permission-denied');
  assert.equal((await invoke('confirmHospitalBedV1',staffId,{id,bedId,admissionReviewed:true})).state,'hospitalConfirmed');
  assert.equal((await invoke('listHospitalBedRequestsV1',patientId)).requests.find(r=>r.id===id).state,'hospitalConfirmed');
  assert.equal((await invoke('updateHospitalBedRequestV1',staffId,{id,action:'admit',reviewed:true})).state,'admitted');
  assert.equal((await invoke('listHospitalBedRequestsV1',patientId)).requests.find(r=>r.id===id).state,'admitted');
  await db.collection('masterProviderMembersV1').doc(staffId).update({active:false});
  await assert.rejects(()=>invoke('updateHospitalBedRequestV1',staffId,{id,action:'release',reviewed:true}),e=>e.code==='permission-denied');
  assert.equal((await db.collection('hospitalBedSlotsV1').doc(bedId).get()).data().state,'occupied');
});

test('directed blood request sync, exact fields, deduplication, consent and bank isolation',async()=>{
  const api=require('../functions/directed_blood_requests')(db);
  const bank='syncBloodBank',staff='syncBloodStaff',other='syncBloodOther',patient='syncBloodPatient',now=Date.now();
  for(const [id,org] of [[staff,bank],[other,'syncOtherBank']]){
    await db.collection('verifiedBloodBanksV1').doc(org).set({active:true,verified:true,name:'Synthetic '+org,cityKey:'sync test city',phone:'0000000000'});
    await db.collection('masterProviderMembersV1').doc(id).set({active:true,role:'bloodBank',duty:'stockManager',organizationId:org,accessUntilMs:now+3600000,minAuthTime:0});
  }
  const invoke=(name,uid,data={},factor='totp')=>api[name].run({data,auth:{uid,token:{email_verified:true,auth_time:Math.floor(Date.now()/1000),firebase:{sign_in_second_factor:factor}}}});
  const payload={organizationId:bank,token:'syncBloodToken1234567890',bloodGroup:'O+',component:'redCells',units:2,consent:true};
  await assert.rejects(()=>invoke('createDirectedBloodRequestV1',patient,{...payload,consent:false}),e=>e.code==='invalid-argument');
  const created=await invoke('createDirectedBloodRequestV1',patient,payload);
  assert.equal(created.state,'requested');
  assert.equal(created.units,2);
  assert.equal(created.bloodGroup,'O+');
  assert.equal(created.component,'redCells');
  assert.equal((await invoke('createDirectedBloodRequestV1',patient,payload)).id,created.id);
  await assert.rejects(()=>invoke('createDirectedBloodRequestV1',patient,{...payload,units:3}),e=>e.code==='failed-precondition');
  assert.deepEqual((await invoke('listAssignedBloodRequestsV1',staff)).requests.find(r=>r.id===created.id),created);
  assert.ok(!(await invoke('listAssignedBloodRequestsV1',other)).requests.some(r=>r.id===created.id));
  await assert.rejects(()=>invoke('listAssignedBloodRequestsV1',staff,{},'phone'),e=>e.code==='permission-denied');
  await assert.rejects(()=>invoke('updateDirectedBloodRequestV1',other,{id:created.id,action:'acknowledge'}),e=>e.code==='permission-denied');
  assert.equal((await invoke('updateDirectedBloodRequestV1',staff,{id:created.id,action:'acknowledge'})).state,'acknowledged');
  assert.equal((await invoke('listMyDirectedBloodRequestsV1',patient)).requests.find(r=>r.id===created.id).state,'acknowledged');
  assert.ok(!(await invoke('listMyDirectedBloodRequestsV1','unrelatedPatient')).requests.some(r=>r.id===created.id));
  await db.collection('masterProviderMembersV1').doc(staff).update({active:false});
  await assert.rejects(()=>invoke('updateDirectedBloodRequestV1',staff,{id:created.id,action:'close'}),e=>e.code==='permission-denied');
  assert.equal((await invoke('updateDirectedBloodRequestV1',patient,{id:created.id,action:'cancel'})).state,'canceled');
});

test('verified Plus doctor schedule publishes patient-visible slots, rejects conflicts and revoked staff',async()=>{
  const schedule=require('../functions/plus_doctor_schedule')(db),appointments=require('../functions/appointments')(db);
  const doctor='scheduleDoctor',patient='schedulePatient',org='scheduleHospital',other='scheduleOther',now=Date.now(),startMs=Math.ceil((now+86400000)/1800000)*1800000;
  await db.collection('verifiedHospitalsV1').doc(org).set({active:true,verified:true,name:'Synthetic schedule hospital',cityKey:'schedule city'});
  for(const uid of [doctor,other]){
    await db.collection('masterProviderMembersV1').doc(uid).set({active:true,role:'hospital',duty:'doctor',organizationId:org,accessUntilMs:now+3600000,minAuthTime:0});
    await db.collection('plusDoctorCredentialsV1').doc(uid).set({status:'approved',organizationId:org,hospitalReviewer:'reviewer1',platformReviewer:'reviewer2',validUntilMs:now+3600000});
    await db.collection('appointmentProvidersV1').doc(uid).set({active:true,organizationId:org,providerName:'Synthetic '+uid});
  }
  const invoke=(module,name,uid,data={},factor='totp')=>module[name].run({data,auth:{uid,token:{email_verified:true,auth_time:Math.floor(Date.now()/1000),firebase:{sign_in_second_factor:factor}}}});
  const publish='publishPlusDoctorSlotV1',list='listPlusDoctorScheduleV1',withdraw='withdrawPlusDoctorSlotV1',payload={startMs,reviewed:true};
  await assert.rejects(()=>invoke(schedule,publish,patient,payload),e=>e.code==='permission-denied');
  await assert.rejects(()=>invoke(schedule,publish,doctor,payload,'phone'),e=>e.code==='permission-denied');
  await assert.rejects(()=>invoke(schedule,publish,doctor,{...payload,reviewed:false}),e=>e.code==='invalid-argument');
  await assert.rejects(()=>invoke(schedule,publish,doctor,{...payload,startMs:startMs+1}),e=>e.code==='invalid-argument');
  const result=await Promise.all([invoke(schedule,publish,doctor,payload),invoke(schedule,publish,doctor,payload)]);
  assert.equal(result[0].id,result[1].id);
  const slotId=result[0].id;
  assert.equal((await invoke(schedule,list,doctor)).slots.length,1);
  assert.equal((await invoke(schedule,list,other)).slots.length,0);
  const offers=await invoke(appointments,'listAppointmentSlotsV1',patient,{city:'schedule city'});
  assert.deepEqual(offers.slots.find(r=>r.id===slotId),{id:slotId,providerName:'Synthetic '+doctor,facility:'Synthetic schedule hospital',city:'schedule city',startMs});
  await assert.rejects(()=>invoke(schedule,withdraw,other,{id:slotId,reviewed:true}),e=>e.code==='permission-denied');
  await invoke(appointments,'requestAppointmentV1',patient,{slotId,consent:true});
  await assert.rejects(()=>invoke(schedule,withdraw,doctor,{id:slotId,reviewed:true}),e=>e.code==='failed-precondition');
  const second=await invoke(schedule,publish,doctor,{startMs:startMs+1800000,reviewed:true});
  assert.equal((await invoke(schedule,withdraw,doctor,{id:second.id,reviewed:true})).state,'withdrawn');
  assert.ok(!(await invoke(appointments,'listAppointmentSlotsV1',patient,{city:'schedule city'})).slots.some(r=>r.id===second.id));
  await db.collection('plusDoctorCredentialsV1').doc(doctor).update({status:'revoked'});
  await assert.rejects(()=>invoke(schedule,list,doctor),e=>e.code==='permission-denied');
});
