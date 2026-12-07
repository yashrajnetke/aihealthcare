const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {runInNewContext} = require('node:vm');

// Exercise the actual exported handler with isolated external dependencies.
function fixture() {
  let validationCalls = 0;
  const forbidden = () => { throw new Error('Unexpected external access'); };
  class FixtureHttpsError extends Error {
    constructor(code, message) { super(message); this.code = code; }
  }
  const exports = {};
  const dependencies = {
    'firebase-functions/v2/https': {onCall: (_, handler) => handler, HttpsError: FixtureHttpsError},
    'firebase-functions/params': {defineSecret: () => ({value: forbidden}), defineString: () => ({value: forbidden})},
    'firebase-admin/app': {initializeApp: () => {}},
    'firebase-admin/firestore': {getFirestore: () => ({collection: forbidden})},
    './validation': {validateQuestion: () => { validationCalls++; return null; }},
    './provider_answer': {},
    './request_policy': {},
    './appointments': () => ({}),
    './hospital_resources': () => ({}),
    './blood_coordination': () => ({}),
    './community_blood': {communityBlood: () => ({api:{}})},
    './donation_reminders': {schedule: () => ({})},
    './private_care_planner': {privateCarePlanner: () => ({})},
    './prescription_records': {prescriptionFunctions: () => ({})},

    './master_provider': () => ({}),
    './plus_doctor_registration': () => ({}),
    './hospital_beds': () => ({}),
    './directed_blood_requests': () => ({}),
    './plus_doctor_schedule': () => ({}),
    './appointment_communication': () => ({}),
    './plus_clinical_records': () => ({}),
    './plus_push_notifications': () => ({}),
  };
  runInNewContext(readFileSync(join(__dirname, 'index.js'), 'utf8'), {
    exports, require: name => {
      if (!Object.hasOwn(dependencies, name)) throw new Error('Unexpected dependency: ' + name);
      return dependencies[name];
    }, fetch: forbidden,
  });
  return {handler: exports.healthEducationV1, calls: () => validationCalls};
}

test('malformed or unverified authentication fails closed before validation and quota access', async () => {
  const {handler, calls} = fixture();
  const verified = {email_verified: true};
  const invalid = [undefined, null, {}, {uid: 'patient'}, {uid: 'patient', token: null},
    {uid: 'patient', token: {email_verified: 'true'}}, {token: verified},
    {uid: '', token: verified}, {uid: 42, token: verified},
    {uid: 'patient/other', token: verified}, {uid: 'x\n', token: verified},
    {uid: 'x'.repeat(129), token: verified}];
  for (const auth of invalid) {
    await assert.rejects(handler({auth}), error => error.code === 'permission-denied');
  }
  await assert.rejects(handler(undefined), error => error.code === 'permission-denied');
  assert.equal(calls(), 0);
});

test('verified valid identity reaches ordinary request validation', async () => {
  const {handler, calls} = fixture();
  for (const uid of ['patient-123', 'custom:patient', 'x'.repeat(128)]) {
    await assert.rejects(handler({auth: {uid, token: {email_verified: true}}, data: {}}),
      error => error.code === 'invalid-argument');
  }
  assert.equal(calls(), 3);
});
