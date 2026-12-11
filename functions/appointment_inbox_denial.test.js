const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {runInThisContext} = require('node:vm');

// Execute the real handlers and policies with synthetic storage and transport.
class FixtureHttpsError extends Error {
  constructor(code, message) { super(message); this.code = code; }
}
const mod = {exports: {}};
const source = readFileSync(join(__dirname, 'appointment_inbox.js'), 'utf8');
runInThisContext('(function(require,module){'+source+'\n})')((name) => {
  if (name === 'firebase-functions/v2/https') return {onCall: (_, handler) => handler, HttpsError: FixtureHttpsError};
  if (name === 'firebase-admin/firestore') return {FieldValue: {serverTimestamp: () => ({toMillis: () => 123})}};
  return require(name);
}, mod);
const {appointmentInboxFunctions, queueAppointmentNotice} = mod.exports;

const id = 'booking_requested';
const validRow = {appointmentId: 'booking', state: 'requested', role: 'patient', read: false, createdAt: {toMillis: () => 123}};
const auth = {uid: 'patient', token: {email_verified: true}};

function fixture(row) {
  let writes = 0;
  let transactions = 0;
  const snapshot = {id, exists: true, data: () => row};
  const events = {
    doc: (noticeId) => { assert.equal(noticeId, id); return {id}; },
    orderBy(field, order) {
      assert.equal(field, 'createdAt');
      assert.equal(order, 'desc');
      return {limit: (n) => { assert.equal(n, 50); return {get: async () => ({docs: [snapshot]})}; }};
    },
  };
  const db = {
    collection(name) {
      assert.equal(name, 'appointmentInboxV1');
      return {doc: (uid) => {
        assert.equal(uid, 'patient');
        return {collection: (name) => { assert.equal(name, 'events'); return events; }};
      }};
    },
    async runTransaction(fn) {
      transactions++;
      return fn({get: async () => snapshot, update: () => { writes++; }});
    },
  };
  return {api: appointmentInboxFunctions(db, {}), counts: () => ({writes, transactions})};
}

test('invalid participant pairs or appointment states never queue either notice', () => {
  let accesses = 0;
  let creates = 0;
  const db = {collection: () => { accesses++; throw new Error('Unexpected storage access'); }};
  const tx = {create: () => { creates++; }};
  for (const args of [
    ['booking', 'requested', 'patient', 'patient'],
    ['booking', 'requested', '../patient', 'provider'],
    ['booking', 'requested', 'patient', null],
    ['../booking', 'requested', 'patient', 'provider'],
    ['booking', 'invented', 'patient', 'provider'],
  ]) {
    assert.throws(() => queueAppointmentNotice(db, tx, ...args), (e) => e.code === 'failed-precondition');
  }
  assert.equal(accesses, 0);
  assert.equal(creates, 0);
});

test('malformed stored notices cannot be listed or acknowledged', async () => {
  for (const row of [
    {...validRow, appointmentId: 'other'},
    {...validRow, state: 'confirmed'},
    {...validRow, role: 'admin'},
    {...validRow, read: 'false'},
    {...validRow, createdAt: null},
    {...validRow, createdAt: {toMillis: () => { throw new Error('Corrupt timestamp'); }}},
    {...validRow, createdAt: {toMillis: () => -1}},
  ]) {
    const {api, counts} = fixture(row);
    assert.deepEqual(await api.listAppointmentInboxV1({auth}), {events: []});
    await assert.rejects(api.markAppointmentNoticeReadV1({auth, data: {id}}), (e) => e.code === 'not-found');
    assert.deepEqual(counts(), {writes: 0, transactions: 1});
  }
});

test('invalid acknowledgement identifiers are rejected before transaction access', async () => {
  const {api, counts} = fixture(validRow);
  for (const invalid of [null, '', '../booking_requested', 'booking_requested\n', 'booking_unknown']) {
    await assert.rejects(api.markAppointmentNoticeReadV1({auth, data: {id: invalid}}), (e) => e.code === 'invalid-argument');
  }
  assert.deepEqual(counts(), {writes: 0, transactions: 0});
});

test('valid notice still appears and permits acknowledgement', async () => {
  const {api, counts} = fixture(validRow);
  assert.deepEqual(await api.listAppointmentInboxV1({auth}), {events: [{id, appointmentId: 'booking', state: 'requested', role: 'patient', read: false, createdMs: 123}]});
  assert.deepEqual(await api.markAppointmentNoticeReadV1({auth, data: {id}}), {read: true});
  assert.deepEqual(counts(), {writes: 1, transactions: 1});
});
