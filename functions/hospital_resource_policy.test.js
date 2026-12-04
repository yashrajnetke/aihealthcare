const test = require('node:test');
const assert = require('node:assert/strict');
const {MAX_AGE_MS, validId, cityKey, validFacility, parseCounts, publicReport} = require('./hospital_resource_policy');
const counts = {generalBeds:5, icuBeds:0, ventilators:2};
const facility = {active:true, name:'Example hospital', cityKey:'pune'};
const now = 1800000000000;
test('counts permit zero but reject invalid, extra or missing fields', () => {
  assert.deepEqual(parseCounts(counts),counts);
  for (const d of [null,[],{...counts,icuBeds:-1},{...counts,icuBeds:1.2},
    {...counts,icuBeds:'2'},{...counts,ventilators:10001},{...counts,patient:'x'},{generalBeds:1}]) {
    assert.equal(parseCounts(d),null);
  }
});
test('valid staff and facility identifiers and normalized city keys', () => {
  assert.equal(validId('hospital_01'),true);
  assert.equal(validId('../other'),false);
  assert.equal(cityKey('  Pune  '),'pune');
  assert.equal(cityKey('Pune\nOther'),null);
  assert.equal(validFacility(facility),true);
  assert.equal(validFacility({...facility,active:false}),false);
  assert.equal(validFacility({...facility,cityKey:'Pune'}),false);
});
test('only fresh active facility reports are returned and no private fields leak', () => {
  const report = {counts,reportedAtMs:now-1000,staffUid:'private'};
  const expected = {facilityId:'f1',name:'Example hospital',city:'pune',...counts,
    reportedAtMs:now-1000,expiresAtMs:now-1000+MAX_AGE_MS};
  assert.deepEqual(publicReport('f1',facility,report,now),expected);
  assert.equal(publicReport('f1',facility,{...report,reportedAtMs:now-MAX_AGE_MS},now),null);
  assert.equal(publicReport('f1',facility,{...report,reportedAtMs:now+1},now),null);
  assert.equal(publicReport('f1',{...facility,active:false},report,now),null);
});
