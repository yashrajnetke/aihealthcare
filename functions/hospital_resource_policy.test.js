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

test('invalid city keys cannot appear in a public availability report', () => {
  const report = {counts, reportedAtMs: now};
  for (const key of [null, undefined, '', ' ', 'Pune', 'pune\n', 42]) {
    const bad = {...facility, cityKey: key};
    assert.equal(validFacility(bad), false);
    assert.equal(publicReport('f1', bad, report, now), null);
  }
});
test('identifiers reject whitespace, line terminators and excess length', () => {
  for (const value of ['f1\n', 'f1\r', 'f1\r\n', 'f1\u2028', 'f1\u2029', 'f 1', '', 'a'.repeat(129)]) {
    assert.equal(validId(value), false);
    assert.equal(publicReport(value, facility, {counts, reportedAtMs: now}, now), null);
  }
  assert.equal(validId('a'.repeat(128)), true);
});
test('invalid epoch values and unsafe expiry arithmetic are rejected', () => {
  for (const [reportedAtMs, clock] of [[0, 1], [-1, 1], [-1, -1], [1, 0], [Number.MAX_SAFE_INTEGER, Number.MAX_SAFE_INTEGER]]) {
    assert.equal(publicReport('f1', facility, {counts, reportedAtMs}, clock), null);
  }
  const report = {counts, reportedAtMs: now - MAX_AGE_MS + 1};
  assert.equal(publicReport('f1', facility, report, now).expiresAtMs, now + 1);
});
