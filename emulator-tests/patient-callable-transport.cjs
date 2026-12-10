const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {after, before, test} = require('node:test');
const {createRequire} = require('node:module');
const {resolve} = require('node:path');
const fnRequire = createRequire(resolve(__dirname, '../functions/package.json'));
const {initializeApp: initAdmin, deleteApp: deleteAdmin} = fnRequire('firebase-admin/app');
const {getAuth: getAdminAuth} = fnRequire('firebase-admin/auth');
const {getFirestore} = fnRequire('firebase-admin/firestore');
const {initializeApp, deleteApp} = require('firebase/app');
const {getAuth, connectAuthEmulator, signInWithEmailAndPassword} = require('firebase/auth');
const {getFunctions, connectFunctionsEmulator, httpsCallable} = require('firebase/functions');
const config = require('../firebase.plus-dev.json');
const {projectId, requireLocalEmulator} = require('./guard.cjs');

requireLocalEmulator();
const authHost = process.env.FIREBASE_AUTH_EMULATOR_HOST || '';
assert.match(authHost, /^(127\.0\.0\.1|localhost):[0-9]+$/);
assert.equal(process.env.GCLOUD_PROJECT, projectId);
const fn = config.emulators.functions;
assert.equal(fn.host, '127.0.0.1');
assert.ok(Number.isSafeInteger(fn.port));

const nonce = randomUUID().replaceAll('-', '');
const hospitalId = 'transportHospital' + nonce;
const bankId = 'transportBank' + nonce;
const cityKey = 'test fixture city';
const phone = '0000000000';
const admin = initAdmin({projectId});
const auth = getAdminAuth(admin);
const db = getFirestore(admin);
const clients = [];

function client(name) {
  const app = initializeApp({projectId, apiKey:'synthetic-key', appId:'synthetic-app'}, name);
  clients.push(app);
  const userAuth = getAuth(app);
  connectAuthEmulator(userAuth, 'http://' + authHost, {disableWarnings:true});
  const functions = getFunctions(app, 'us-central1');
  connectFunctionsEmulator(functions, fn.host, fn.port);
  return {userAuth, call: async (name, data = {}) =>
    (await httpsCallable(functions, name, {timeout:15000})(data)).data};
}
async function signIn(name, emailVerified) {
  const c = client(name);
  const email = name + nonce + '@example.test', password = randomUUID();
  await auth.createUser({email, password, emailVerified});
  await signInWithEmailAndPassword(c.userAuth, email, password);
  return c.call;
}
const unauth = client('signed-out').call;
let patient, unrelated, unverified;
before(async () => {
  const facility = {active:true,verified:true,cityKey,phone};
  await Promise.all([
    db.collection('verifiedBloodBanksV1').doc(bankId).set({...facility,name:'Synthetic bank'}),
    db.collection('verifiedHospitalsV1').doc(hospitalId).set({...facility,name:'Synthetic hospital'}),
  ]);
  [patient, unrelated, unverified] = await Promise.all([
    signIn('patient', true), signIn('other', true), signIn('unverified', false),
  ]);
});
after(async () => {
  await Promise.all(clients.map(deleteApp));
  await db.terminate();
  await deleteAdmin(admin);
});
const denied = err => err.code === 'functions/permission-denied';

test('real callable transport accepts a verified patient blood request and returns owner status', async () => {
  const create = 'createDirectedBloodRequestV1', list = 'listMyDirectedBloodRequestsV1';
  const choice = (await patient('listDirectedBloodBanksV1', {city:cityKey})).banks;
  assert.deepEqual(choice.find(row=>row.organizationId===bankId), {
    organizationId:bankId, bankName:'Synthetic bank', phone,
  });
  const payload = {organizationId:bankId, token:nonce, bloodGroup:'B-', component:'redCells', units:2, consent:true};
  const request = await patient(create, payload);
  assert.ok(request.id);
  assert.deepEqual([request.organizationId,request.bloodGroup,request.component,request.units,request.state],
    [bankId,'B-','redCells',2,'requested']);
  assert.deepEqual(await patient(create, payload), request);
  assert.deepEqual((await patient(list)).requests.find(r=>r.id===request.id), request);
  assert.ok(!(await unrelated(list)).requests.some(r=>r.id===request.id));
  await assert.rejects(patient('listAssignedBloodRequestsV1'), denied);
  await assert.rejects(unverified(list), denied);
  await assert.rejects(unauth(list), denied);
});

test('real callable transport accepts a verified patient bed request and isolates its status', async () => {
  const create = 'requestHospitalBedV1', list = 'listHospitalBedRequestsV1';
  const request = await patient(create, {hospitalId,type:'general',token:nonce,consent:true});
  assert.ok(request.id);
  assert.deepEqual([request.hospitalId,request.type,request.state], [hospitalId,'general','requested']);
  assert.deepEqual((await patient(list)).requests.find(r=>r.id===request.id), request);
  assert.ok(!(await unrelated(list)).requests.some(r=>r.id===request.id));
  await assert.rejects(patient('listAssignedHospitalBedRequestsV1'), denied);
  await assert.rejects(unverified(list), denied);
  await assert.rejects(unauth(list), denied);
});
