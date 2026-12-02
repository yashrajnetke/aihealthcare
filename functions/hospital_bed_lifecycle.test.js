const {test}=require('node:test');
const assert=require('node:assert/strict');
const life=require('./hospital_bed_lifecycle');
const now=1700000000000;
test('pending request expires exactly at deadline; malformed deadlines fail closed',()=>{
  const r={state:'requested',expiresMs:now+life.pendingMs};
  assert.equal(life.stateAt(r,now),'requested');
  assert.equal(life.stateAt(r,r.expiresMs),'expired');
  assert.equal(life.stateAt({state:'requested'},now),'expired');
  assert.equal(life.isActive(r,r.expiresMs),false);
});
test('confirmed and admitted beds do not expire automatically',()=>{
  for(const state of ['hospitalConfirmed','admitted']){
    const r={state,expiresMs:now-1};
    assert.equal(life.stateAt(r,now),state);
    assert.equal(life.isActive(r,now),true);
    assert.equal(life.decision(r,'cancel','patient',now),null);
  }
});
test('only pending requests can be canceled or declined',()=>{
  const r={state:'requested',expiresMs:now+1000};
  assert.equal(life.decision(r,'cancel','patient',now),'canceled');
  assert.equal(life.decision(r,'decline','staff',now),'declined');
  assert.equal(life.decision(r,'decline','patient',now),null);
  assert.equal(life.decision(r,'admit','staff',now),null);
  assert.equal(life.decision(r,'cancel','patient',now+1000),null);
});
test('admission and release are restricted to staff and correct state',()=>{
  const r={state:'hospitalConfirmed'};
  assert.equal(life.decision(r,'admit','staff',now),'admitted');
  assert.equal(life.decision(r,'admit','patient',now),null);
  assert.equal(life.decision(r,'release','staff',now),'released');
  assert.equal(life.decision({state:'admitted'},'release','staff',now),'released');
  assert.equal(life.decision({state:'released'},'release','staff',now),null);
});
test('duplicate lock isolates patient, hospital and category',()=>{
  const first=life.lockId('p1','h1','icu');
  assert.equal(first,life.lockId('p1','h1','icu'));
  for(const args of [['p2','h1','icu'],['p1','h2','icu'],['p1','h1','general']])
    assert.notEqual(first,life.lockId(...args));
});
