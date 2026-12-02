const {test} = require('node:test');
const assert = require('node:assert/strict');
const p = require('./hospital_bed_policy');
test('only verified, active hospitals with contact and correct city are accepted', () => {
  const h = {verified:true,active:true,cityKey:'pune',name:'Test facility',phone:'1234567890'};
  assert.equal(p.hospital(h,'pune'),true);
  for (const changes of [{verified:false},{active:false},{phone:''},{name:''},{cityKey:'other'}]) {
    assert.equal(p.hospital({...h,...changes},'pune'),false);
  }
});
test('stale, future, reserved and malformed bed inventory is rejected', () => {
  const now=1700000000000;
  const b={state:'available',hospitalId:'h1',type:'icu',updatedMs:now};
  assert.equal(p.offer(b,now),true);
  for (const changes of [{updatedMs:now-300001},{updatedMs:now+1},{state:'reserved'},{type:'other'},{hospitalId:'a/b'}]) {
    assert.equal(p.offer({...b,...changes},now),false);
  }
});
test('request tokens are owner-bound and path input is checked', () => {
  assert.equal(p.requestId('u1','token'),p.requestId('u1','token'));
  assert.notEqual(p.requestId('u1','token'),p.requestId('u2','token'));
  assert.equal(p.uid('a/b'),false);
  assert.equal(p.uid('..'),false);
  assert.equal(p.city(' Pune '),'pune');
  assert.equal(p.city('a\nb'),null);
});
