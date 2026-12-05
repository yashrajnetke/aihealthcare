const {test}=require('node:test');
const assert=require('node:assert/strict');
const p=require('./master_provider_policy');
test('membership is explicit and organization scoped',()=>{
  assert.equal(p.activeMember({active:true,organizationId:'h1',role:'hospital'}),true);
  for(const role of ['patient','admin',null]) assert.equal(p.activeMember({active:true,organizationId:'h1',role}),false);
  assert.equal(p.activeMember({active:false,organizationId:'h1',role:'bloodBank'}),false);
});
test('physical bed review never overwrites reservations or admissions',()=>{
  for(const state of ['reserved','occupied']) assert.equal(p.canUpdateBed({hospitalId:'h1',state},'h1'),false);
  assert.equal(p.canUpdateBed({hospitalId:'h2',state:'available'},'h1'),false);
  assert.equal(p.canUpdateBed({hospitalId:'h1',state:'needsReview'},'h1'),true);
});
test('stock is a nonnegative integer with explicit review and revision',()=>{
  const row={group:'O+',component:'redCells',units:12,version:0,reviewed:true};
  assert.equal(p.validStock(row),true);
  for(const changes of [{units:-1},{units:0.5},{units:10001},{version:-1},{reviewed:false},{group:'X'}]) assert.equal(p.validStock({...row,...changes}),false);
});
