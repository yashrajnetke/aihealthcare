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
test('Firestore reserved document IDs fail before database access', () => {
  for (const value of ['__reserved__','____','__id123__']) {
    assert.equal(p.id(value),false,value);
    assert.equal(p.uid(value),false,value);
  }
  for (const value of ['h_1','_h_','__prefix','suffix__']) {
    assert.equal(p.id(value),true,value);
    assert.equal(p.uid(value),true,value);
  }
});
test('hospital verification requires a real normalized city key', () => {
  const h={verified:true,active:true,name:'Test facility',phone:'1234567890'};
  for (const area of [undefined,null,'',' ','Pune',' pune ','a\nb',123]) {
    assert.equal(p.hospital({...h,cityKey:area},area),false,String(area));
  }
  assert.equal(p.hospital({...h,cityKey:'pune'},'pune'),true);
});
test('availability requires positive safe integer clocks and timestamps', () => {
  const now=1700000000000;
  const b={state:'available',hospitalId:'h1',type:'icu',updatedMs:now};
  for (const clock of [String(now),now+0.5,0,-1,NaN,Infinity,Number.MAX_SAFE_INTEGER+1]) {
    assert.equal(p.offer(b,clock),false,String(clock));
  }
  assert.equal(p.fresh(0,1),false);
  assert.equal(p.fresh(-1,1),false);
  assert.equal(p.fresh(now-300000,now),true);
  assert.equal(p.fresh(now-300001,now),false);
});
