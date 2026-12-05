const {test}=require('node:test');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const {createRequire}=require('node:module');
const {resolve}=require('node:path');
const {requireLocalEmulator,projectId}=require('./guard.cjs');
const req=createRequire(resolve(__dirname,'../functions/package.json'));
const {initializeApp,deleteApp}=req('firebase-admin/app');
const {getAuth}=req('firebase-admin/auth');
const {getFirestore}=req('firebase-admin/firestore');
test('synthetic developer account, complete fixture set, renewal and revocation',async()=>{
  requireLocalEmulator();
  assert.match(process.env.FIREBASE_AUTH_EMULATOR_HOST||'',/^(127\.0\.0\.1|localhost):[0-9]+$/);
  assert.equal(process.env.GCLOUD_PROJECT,projectId);
  const run=action=>execFileSync(process.execPath,[resolve(__dirname,'../functions/scripts/seed-plus-developer.cjs'),action],{encoding:'utf8',stdio:['ignore','pipe','pipe']});
  const app=initializeApp({projectId},'plus-fixture-check'),db=getFirestore(app),auth=getAuth(app);
  const uid='aihc-development-owner';
  try{
    assert.match(run('setup'),/LOCAL EMULATOR ONLY/);
    const user=await auth.getUser(uid);
    assert.equal(user.email,'developer@aihc.test');
    assert.equal(user.emailVerified,true);
    const member=(await db.collection('masterProviderMembersV1').doc(uid).get()).data();
    assert.equal(member.duty,'bedManager');
    assert.equal(member.active,true);
    assert.equal((await db.collection('hospitalBedSlotsV1').where('hospitalId','==','synthetic-dev-hospital').get()).size,5);
    assert.equal((await db.collection('bloodBankReportedStockV1').where('organizationId','==','synthetic-dev-blood-bank').get()).size,32);
    assert.equal((await db.collection('hospitalBedRequestsV1').doc('dev-request-01').get()).data().synthetic,true);
    assert.match(run('renew'),/Password unchanged/);
    run('revoke');
    assert.equal((await db.collection('masterProviderMembersV1').doc(uid).get()).data().active,false);
    assert.equal((await db.collection('hospitalBedStaffV1').doc(uid).get()).data().active,false);
    await assert.rejects(()=>auth.getUser(uid),e=>e.code==='auth/user-not-found');
    assert.throws(()=>run('setup'));
  }finally{await db.terminate();await deleteApp(app);}
});
