const projectId = 'demo-aihealthcare';
function requireLocalEmulator() {
  const host = process.env.FIRESTORE_EMULATOR_HOST || '';
  if (!/^(127\.0\.0\.1|localhost):[0-9]+$/.test(host)) {
    throw new Error('Tests require a local Firestore emulator. Refusing remote access.');
  }
  if (process.env.GCLOUD_PROJECT && process.env.GCLOUD_PROJECT !== projectId) {
    throw new Error('Unexpected project. Refusing access.');
  }
  return host;
}
module.exports = {projectId, requireLocalEmulator};
