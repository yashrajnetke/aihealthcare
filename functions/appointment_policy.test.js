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
