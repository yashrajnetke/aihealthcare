// Local development only. This script cannot connect to the real AIHC project.
const {randomBytes}=require('node:crypto');
const {initializeApp,deleteApp}=require('firebase-admin/app');
const {getAuth}=require('firebase-admin/auth');
const {getFirestore}=require('firebase-admin/firestore');
const projectId='demo-aihealthcare';
const email='developer@aihc.test';
const uid='aihc-development-owner';
const local=h=>typeof h==='string'&&/^(127\.0\.0\.1|localhost):[0-9]+$/.test(h);
async function main(){
  if(!local(process.env.FIREBASE_AUTH_EMULATOR_HOST)||!local(process.env.FIRESTORE_EMULATOR_HOST)||
    process.env.GCLOUD_PROJECT!==projectId)
    throw new Error('Refusing to run: both local emulators and demo-aihealthcare project required.');
  const app=initializeApp({projectId},'isolated-plus-dev-seed');
  const auth=getAuth(app),db=getFirestore(app);
  try{
    const password=randomBytes(24).toString('base64url')+'!Aa7';
    try{
      const existing=await auth.getUser(uid);
      if(existing.email!==email)throw new Error('Unexpected local account; refusing overwrite.');
      await auth.updateUser(uid,{password,emailVerified:true,disabled:false});
    }catch(e){
      if(e.code!=='auth/user-not-found')throw e;
      await auth.createUser({uid,email,password,emailVerified:true,displayName:'Local development tester'});
    }
    const org='synthetic-dev-hospital';
    const grant={active:true,role:'hospital',duty:'bedManager',organizationId:org,
      accessUntilMs:Date.now()+8*60*60*1000,minAuthTime:Math.floor(Date.now()/1000)};
    const batch=db.batch();
    batch.set(db.collection('verifiedHospitalsV1').doc(org),{active:true,verified:true,name:'Synthetic development hospital',cityKey:'test city',phone:'0000000000'});
    batch.set(db.collection('masterProviderMembersV1').doc(uid),grant);
    await batch.commit();
    process.stdout.write('LOCAL EMULATOR ONLY\nEmail: '+email+'\nPassword: '+password+'\nGrant: synthetic hospital bed manager, 8 hours. Production MFA remains enforced.\n');
  }finally{await db.terminate();await deleteApp(app);}
}
main().catch(e=>{process.stderr.write('Local setup failed: '+(e.code||e.message)+'\n');process.exitCode=1;});
