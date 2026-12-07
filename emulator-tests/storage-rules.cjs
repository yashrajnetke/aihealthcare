const {before, after, test} = require('node:test');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {initializeTestEnvironment, assertSucceeds, assertFails} = require('@firebase/rules-unit-testing');
const {ref, uploadBytes, getBytes, deleteObject, updateMetadata, listAll} = require('firebase/storage');

const projectId = 'demo-aihc-storage';
let env;
const path = id => 'medicalReportsV1/patientA/' + id;
const pdf = Uint8Array.from([37, 80, 68, 70, 45]);
const metadata = {contentType: 'application/pdf'};
const id = n => n.toString(16).padStart(32, '0');
const object = (context, key) => ref(context.storage('gs://' + projectId + '.appspot.com'), key);
const patient = () => env.authenticatedContext('patientA', {email_verified: true});

before(async () => {
  if (!process.env.FIREBASE_STORAGE_EMULATOR_HOST) throw new Error('Storage emulator required');
  env = await initializeTestEnvironment({
    projectId,
    storage: {rules: readFileSync(join(__dirname, '..', 'storage.rules'), 'utf8')},
  });
});
after(async () => { if (env) await env.cleanup(); });

test('verified owner can upload, retrieve and delete an attachment', async () => {
  const own = object(patient(), path(id(1)));
  await assertSucceeds(uploadBytes(own, pdf, metadata));
  await assertSucceeds(getBytes(own));
  await assertSucceeds(deleteObject(own));
});

test('anonymous, other-account and unverified access are denied', async () => {
  const own = object(patient(), path(id(2)));
  await assertSucceeds(uploadBytes(own, pdf, metadata));
  for (const context of [
    env.unauthenticatedContext(),
    env.authenticatedContext('patientB', {email_verified: true}),
    env.authenticatedContext('patientA', {email_verified: false}),
  ]) {
    await assertFails(getBytes(object(context, path(id(2)))));
    await assertFails(deleteObject(object(context, path(id(2)))));
    await assertFails(uploadBytes(object(context, path(id(3))), pdf, metadata));
  }
  await assertSucceeds(deleteObject(own));
});

test('reject zero bytes, oversized objects, invalid MIME, custom metadata and invalid identifier', async () => {
  const owner = patient();
  await assertFails(uploadBytes(object(owner, path(id(4))), new Uint8Array(0), metadata));
  await assertFails(uploadBytes(object(owner, path(id(5))), new Uint8Array(10 * 1024 * 1024 + 1), metadata));
  await assertFails(uploadBytes(object(owner, path(id(6))), pdf, {contentType:'text/html'}));
  await assertFails(uploadBytes(object(owner, path(id(7))), pdf,
    {contentType:'application/pdf', customMetadata:{firebaseStorageDownloadTokens:'public-token'}}));
  await assertFails(uploadBytes(object(owner, path('patient-name.pdf')), pdf, metadata));
  await assertFails(uploadBytes(object(owner, 'unrelated/' + id(8)), pdf, metadata));
});

test('existing objects cannot be replaced or edited, and listing is denied', async () => {
  const owner = patient();
  const own = object(owner, path(id(9)));
  await assertSucceeds(uploadBytes(own, pdf, metadata));
  await assertFails(uploadBytes(own, pdf, metadata));
  await assertFails(updateMetadata(own, {contentType:'image/png'}));
  await assertFails(listAll(object(owner, 'medicalReportsV1/patientA')));
  await assertSucceeds(deleteObject(own));
});
