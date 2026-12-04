const {test}=require('node:test');
const assert=require('node:assert/strict');
const {validId,cityKey,validSlot,transition}=require('./appointment_policy');
test('valid slot requires server-owned provider and future bounded timestamp',()=>{
 const now=100000;
 const slot={providerUid:'doctor1',providerName:'Example',facility:'Clinic',cityKey:'pune',startMs:now+1000,state:'available'};
 assert.equal(validSlot(slot,now),true);
 for(const change of [{state:'requested'},{startMs:now},{providerUid:'../x'},{startMs:now+91*86400000}]) assert.equal(validSlot({...slot,...change},now),false);
 assert.equal(validId('../x'),false);
 assert.equal(cityKey('  Pune  '),'pune');
});
test('only assigned provider confirms or declines, only patient cancels',()=>{
 const r={patientUid:'patient1',providerUid:'doctor1',startMs:2000,state:'requested'};
 assert.equal(transition(r,'doctor1','confirm',1000),'confirmed');
 assert.equal(transition(r,'doctor1','decline',1000),'declined');
 assert.equal(transition(r,'patient1','cancel',1000),'canceled');
 assert.equal(transition(r,'patient1','confirm',1000),null);
 assert.equal(transition(r,'stranger','cancel',1000),null);
 assert.equal(transition(r,'doctor1','confirm',2000),null);
 assert.equal(transition({...r,state:'canceled'},'doctor1','confirm',1000),null);
 assert.equal(transition({...r,state:'confirmed'},'patient1','cancel',1000),'canceled');
});

test('only assigned provider may withdraw a future confirmed appointment',()=>{
 const r={patientUid:'patient1',providerUid:'doctor1',startMs:2000,state:'confirmed'};
 assert.equal(transition(r,'doctor1','withdraw',1000),'providerCanceled');
 for(const actor of ['patient1','stranger']) assert.equal(transition(r,actor,'withdraw',1000),null);
 assert.equal(transition(r,'doctor1','withdraw',2000),null);
 for(const state of ['requested','declined','canceled','providerCanceled']) assert.equal(transition({...r,state},'doctor1','withdraw',1000),null);
});

test('reservation identity and retries are checked against the complete record',()=>{
 const {matchesReservedSlot,recoverActiveRequest}=require('./appointment_policy');
 const record={patientUid:'patient1',slotId:'slot1',providerUid:'doctor1',providerName:'Doctor',facility:'Clinic',cityKey:'pune',startMs:2000,state:'requested'};
 const slot={...record,requestId:'request1'};
 assert.equal(matchesReservedSlot(slot,record,'request1'),true);
 assert.deepEqual(recoverActiveRequest('slot1',slot,record,'patient1'),{id:'request1',state:'requested'});
 assert.equal(recoverActiveRequest('slot1',slot,record,'patient2'),null);
 assert.equal(recoverActiveRequest('slot2',slot,record,'patient1'),null);
 for(const change of [{requestId:'request2'},{providerUid:'doctor2'},{providerName:'Other doctor'},{facility:'Other clinic'},{cityKey:'mumbai'},{startMs:3000},{state:'available'}]){
   assert.equal(matchesReservedSlot({...slot,...change},record,'request1'),false);
 }
 assert.equal(recoverActiveRequest('slot1',{...slot,facility:'Other clinic'},record,'patient1'),null);
 assert.deepEqual(recoverActiveRequest('slot1',{...slot,state:'confirmed'},{...record,state:'confirmed'},'patient1'),{id:'request1',state:'confirmed'});
});
