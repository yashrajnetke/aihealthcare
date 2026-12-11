const {test}=require('node:test');
const assert=require('node:assert/strict');
const Module=require('node:module');
const fs=require('node:fs');
const filename=require.resolve('./appointment_communication');
const isolated=new Module(filename,module);
isolated.filename=filename;
isolated.require=name=>{
  if(name==='firebase-functions/v2/https')return {onCall:(_,handler)=>handler,HttpsError:class extends Error{constructor(code,message){super(message);this.code=code;}}};
  if(name==='firebase-admin/firestore')return {FieldValue:{}};
  return require(name);
};
isolated._compile(fs.readFileSync(filename,'utf8'),filename);
const makeHandlers=isolated.exports;
function setup(rows,enabled=true){
  const now=Date.now();
  const records={
    'appointmentRequestsV1/appt':{patientUid:'patient1',providerUid:'doctor1',slotId:'slot1',state:'confirmed',startMs:now},
    'appointmentSlotsV1/slot1':{providerUid:'doctor1',organizationId:'hospital1'},
    'appointmentCommunicationV1/appt':{patientUid:'patient1',providerUid:'doctor1',organizationId:'hospital1',enabled,count:50},
    'masterProviderMembersV1/doctor1':{active:true,role:'hospital',duty:'doctor',organizationId:'hospital1',accessUntilMs:now+60000,minAuthTime:0},
    'plusDoctorCredentialsV1/doctor1':{status:'approved',organizationId:'hospital1',hospitalReviewer:'reviewer1',platformReviewer:'reviewer2',validUntilMs:now+60000},
    'verifiedHospitalsV1/hospital1':{active:true,verified:true},
    'appointmentProvidersV1/doctor1':{active:true,organizationId:'hospital1'}
  };
  const collection=path=>({doc:id=>({path:path+'/'+id,collection:name=>collection(path+'/'+id+'/'+name)}),orderBy:()=>({limit:()=>({path})})});
  const db={collection,runTransaction:fn=>fn({get:async ref=>ref.path.endsWith('/messages')?{docs:rows.map(([id,value])=>({id,data:()=>value}))}:{data:()=>records[ref.path]}})};
  const call=uid=>makeHandlers(db).listAppointmentCommunicationV1({auth:{uid,token:{email_verified:true,auth_time:Math.floor(now/1000),firebase:{sign_in_second_factor:'totp'}}},data:{appointmentId:'appt'}});
  return call;
}
const valid={sequence:1,role:'patient',text:'Thank you.',createdMs:1700000000000};
const validId='a'.repeat(64);
test('both participants receive only valid role-specific administrative messages',async()=>{
  const doctor={...valid,sequence:2,role:'doctor',text:'Please contact the clinic to discuss rescheduling.'};
  const rows=[[validId,{...valid,privateNote:'synthetic hidden field'}],['b'.repeat(64),doctor],['c'.repeat(64),{...valid,text:'synthetic private medical note'}],['d'.repeat(64),{...valid,role:'doctor',text:'I need help rescheduling.'}]];
  const call=setup(rows);
  for(const uid of ['patient1','doctor1'])assert.deepEqual((await call(uid)).messages,[{id:validId,...valid},{id:'b'.repeat(64),...doctor}]);
});
test('invalid IDs, roles, sequence numbers and timestamps are omitted',async()=>{
  const malformed=[['invalid',valid],[validId,undefined],[validId,{...valid,role:'constructor'}],[validId,{...valid,role:['patient']}],[validId,{...valid,sequence:0}],[validId,{...valid,sequence:51}],[validId,{...valid,sequence:1.5}],[validId,{...valid,createdMs:0}],[validId,{...valid,createdMs:'1700000000000'}],[validId,{...valid,createdMs:Infinity}],[validId,{...valid,createdMs:Date.now()+60000}]];
  assert.deepEqual((await setup(malformed)('patient1')).messages,[]);
});
test('unrelated users and doctors after consent withdrawal remain denied',async()=>{
  const call=setup([[validId,valid]],false);
  for(const uid of ['other','doctor1'])await assert.rejects(call(uid),{code:'permission-denied'});
  assert.deepEqual((await call('patient1')).messages,[{id:validId,...valid}]);
});
