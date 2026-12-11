const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { createRequire } = require('node:module');
const file = require.resolve('./plus_doctor_schedule');
const realRequire = createRequire(file);
class HttpsError extends Error {
  constructor(code, message) { super(message); this.code = code; }
}
function fixture(rows, { mfa = true, active = true } = {}) {
  const now = Date.now();
  const auth = {uid: 'doctor1', token: {email_verified: true,
    auth_time: Math.floor(now / 1000), firebase: {sign_in_second_factor: mfa ? 'totp' : 'phone'}}};
  const data = {
    masterProviderMembersV1: {active, organizationId: 'hospital2', role: 'hospital', duty: 'doctor', accessUntilMs: now + 60000, minAuthTime: 0},
    plusDoctorCredentialsV1: {status: 'approved', organizationId: 'hospital2', hospitalReviewer: 'reviewer1', platformReviewer: 'reviewer2', validUntilMs: now + 60000},
    appointmentProvidersV1: {active: true, organizationId: 'hospital2', providerName: 'Test Doctor'},
    verifiedHospitalsV1: {active: true, verified: true, name: 'Test Hospital', cityKey: 'test city'},
  };
  let queried = false;
  const db = {collection(name) {
    if (name !== 'appointmentSlotsV1') return {doc: () => ({get: async () => ({data: () => data[name]})})};
    const query = {where() { return this; }, orderBy() { return this; }, limit() { return this; },
      async get() { queried = true; return {docs: rows.map(([id, row]) => ({id, data: () => row}))}; }};
    return query;
  }};
  const mod = {exports: {}};
  vm.runInThisContext('(function(require,module){' + fs.readFileSync(file, 'utf8') + '\n})', {filename: file})(name => {
    if (name === 'firebase-functions/v2/https') return {onCall: (_, handler) => handler, HttpsError};
    if (name === 'firebase-admin/firestore') return {FieldValue: {}};
    return realRequire(name);
  }, mod);
  return {run: () => mod.exports(db).listPlusDoctorScheduleV1({auth}), queried: () => queried};
}
const row = (organizationId, providerUid = 'doctor1') => ({organizationId, providerUid,
  providerName: 'Test Doctor', facility: 'Test Hospital', cityKey: 'test city', startMs: Date.now() + 60000, state: 'available'});
test('returns only slots belonging to the currently authorized hospital and doctor', async () => {
  const allowed = row('hospital2');
  const f = fixture([['old', row('hospital1')], ['current', allowed], ['legacy', row(undefined)], ['foreign', row('hospital2', 'doctor2')]]);
  assert.deepEqual(await f.run(), {slots: [{id: 'current', providerName: allowed.providerName,
    facility: allowed.facility, city: allowed.cityKey, startMs: allowed.startMs, state: allowed.state}]});
});
test('old hospital and unscoped legacy records produce an empty list', async () => {
  assert.deepEqual(await fixture([['old', row('hospital1')], ['legacy', row(undefined)]]).run(), {slots: []});
});
test('denies missing TOTP before the schedule query', async () => {
  const f = fixture([['current', row('hospital2')]], {mfa: false});
  await assert.rejects(f.run(), {code: 'permission-denied'});
  assert.equal(f.queried(), false);
});
test('denies revoked membership before the schedule query', async () => {
  const f = fixture([['current', row('hospital2')]], {active: false});
  await assert.rejects(f.run(), {code: 'permission-denied'});
  assert.equal(f.queried(), false);
});
