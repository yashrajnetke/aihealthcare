const {test}=require('node:test');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const {runInNewContext}=require('node:vm');

const now=Date.now();
const initial={kind:'donation',state:'confirmed',patientUid:'patient-1',startMs:now+600000,reminderMs:now-1000};
const transient=Object.assign(new Error('temporarily unavailable'),{code:'messaging/server-unavailable'});
function fixture(record=initial){
  let current={...record},lookups=0;
  const module={exports:{}};
  const deps={
    'firebase-admin/firestore':{},'firebase-functions/v2/scheduler':{},'firebase-admin/messaging':{},
    './community_blood':{validToken:t=>t==='synthetic-token'},
  };
  runInNewContext(readFileSync(join(__dirname,'donation_reminders.js'),'utf8'),{
    module,require:name=>{if(!Object.hasOwn(deps,name))throw Error(name);return deps[name];},Date,
  });
  const query={where:()=>query,orderBy:()=>query,limit:()=>query,get:async()=>({docs:[{ref:'appointment',id:'appointment'}]})};
  const db={collection:name=>name==='appointmentRequestsV1'?query:{doc:uid=>{
    lookups++;assert.equal(typeof uid,'string');assert.ok(uid.length&&!uid.includes('/'));return 'token';
  }},runTransaction:async fn=>fn({get:async ref=>({data:()=>ref==='appointment'?{...current}:{token:'synthetic-token'}}),update:(_ref,patch)=>Object.assign(current,patch)})};
  return {run:send=>module.exports.deliverDue(db,now,send),get:()=>current,change:patch=>Object.assign(current,patch),lookups:()=>lookups};
}

test('transient send failure rearms only the original confirmed donation',async()=>{
  const f=fixture();
  await assert.rejects(f.run(async()=>{assert.equal(f.get().reminderMs,null);throw transient;}),/temporarily unavailable/);
  assert.equal(f.get().reminderMs,now);
});
test('changed identity, type or start cannot rearm the old reminder',async()=>{
  for(const change of [{patientUid:'patient-2'},{kind:'consultation'},{startMs:now+1200000},{state:'canceled'},{reminderMs:now+10000}]){
    const f=fixture();
    await assert.rejects(f.run(async()=>{f.change(change);throw transient;}),/temporarily unavailable/);
    assert.equal(f.get().reminderMs,change.reminderMs??null);
  }
});
test('malformed patient IDs cannot trigger token lookup or delivery',async()=>{
  for(const patientUid of [undefined,null,'','a/b','..','a\n','x'.repeat(129)]){
    const f=fixture({...initial,patientUid});
    await f.run(async()=>assert.fail('unexpected delivery'));
    assert.equal(f.lookups(),0);
    assert.equal(f.get().reminderMs,null);
  }
});
test('valid delivery clears due occurrence and invalid token errors do not rearm',async()=>{
  const f=fixture();let count=0;
  await f.run(async msg=>{count++;assert.equal(msg.token,'synthetic-token');assert.equal(msg.data.screen,'donationAppointments');});
  assert.equal(count,1);assert.equal(f.get().reminderMs,null);
  const g=fixture();await g.run(async()=>{throw Object.assign(new Error('expired'),{code:'messaging/registration-token-not-registered'});});
  assert.equal(g.get().reminderMs,null);
});
