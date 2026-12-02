// Local development only. Never connects to the real AIHC project.
const {randomBytes}=require('node:crypto');
const {initializeApp,deleteApp}=require('firebase-admin/app');
const {getAuth}=require('firebase-admin/auth');
const {getFirestore}=require('firebase-admin/firestore');
const projectId='demo-aihealthcare';
const email='developer@aihc.test';
const uid='aihc-development-owner';
const local=h=>typeof h==='string'&&/^(127\.0\.0\.1|localhost):[0-9]+$/.test(h);
async function main(){
  const action=process.argv[2]||'setup';
  if(!['setup','renew','rotate','revoke'].includes(action)||process.argv.length>3)
    throw new Error('Use setup, renew, rotate or revoke.');
  if(!local(process.env.FIREBASE_AUTH_EMULATOR_HOST)||!local(process.env.FIRESTORE_EMULATOR_HOST)||
    process.env.GCLOUD_PROJECT!==projectId)
    throw new Error('Refusing to run: both local emulators and demo-aihealthcare project required.');
  const app=initializeApp({projectId},'isolated-plus-dev-seed');
  const auth=getAuth(app),db=getFirestore(app);
  const member=db.collection('masterProviderMembersV1').doc(uid);
  const lifecycle=db.collection('localDevelopmentLifecycleV1').doc(uid);
  try{
    let existing=null;
    try{existing=await auth.getUser(uid);}catch(e){if(e.code!=='auth/user-not-found')throw e;}
    if(existing&&existing.email!==email)throw new Error('Unexpected local account; refusing overwrite.');
    if(action==='revoke'){
      // Block future setup/renewal in this emulator dataset before removing the account.
      const batch=db.batch();
      batch.set(lifecycle,{closed:true,closedAtMs:Date.now()});
      batch.set(member,{active:false,accessUntilMs:0,minAuthTime:Math.floor(Date.now()/1000)+1},{merge:true});
      batch.set(db.collection('hospitalBedStaffV1').doc(uid),{active:false},{merge:true});
      await batch.commit();
      if(existing){await auth.updateUser(uid,{disabled:true});await auth.revokeRefreshTokens(uid);await auth.deleteUser(uid);}
      process.stdout.write('Local development access closed. Account removed if present.\n');
      return;
    }
    const state=(await lifecycle.get()).data();
    if(state?.closed===true)throw new Error('Development access has been closed for this dataset.');
    if(!existing&&action!=='setup')throw new Error('Run setup first.');
    if(existing?.disabled)throw new Error('Account is disabled; refusing automatic reactivation.');
    let password=null;
    if(!existing||action==='rotate'){
      password=randomBytes(24).toString('base64url')+'!Aa7';
      if(existing){await auth.updateUser(uid,{password});await auth.revokeRefreshTokens(uid);}
      else await auth.createUser({uid,email,password,emailVerified:true,displayName:'Local development tester'});
    }
    const now=Date.now(),org='synthetic-dev-hospital';
    const prior=(await member.get()).data();
    const grant={active:true,role:'hospital',duty:'bedManager',organizationId:org,
      accessUntilMs:now+8*60*60*1000,
      minAuthTime:password?Math.floor(now/1000):Math.max(0,prior?.minAuthTime??0)};
    const batch=db.batch();
    batch.set(db.collection('verifiedHospitalsV1').doc(org),{active:true,verified:true,name:'Synthetic development hospital',cityKey:'test city',phone:'0000000000'});
    // All fixture records are synthetic and remain in the local emulator.
    batch.set(member,grant);
    batch.set(db.collection('hospitalBedStaffV1').doc(uid),{active:true,hospitalId:org});
    const fixtures=[
      ['dev-general-01','general','available'],
      ['dev-general-02','general','needsReview'],
      ['dev-icu-01','icu','available'],
      ['dev-oxygen-01','oxygen','unavailable'],
      ['dev-pediatric-01','pediatric','available'],
    ];
    // Never reset existing inventory during ordinary access renewal.
    if(action==='setup'){
      for(const [id,type,state] of fixtures){
        const ref=db.collection('hospitalBedSlotsV1').doc(id);
        if(!(await ref.get()).exists)batch.create(ref,{hospitalId:org,type,state,updatedMs:now,synthetic:true});
      }
      const request=db.collection('hospitalBedRequestsV1').doc('dev-request-01');
      if(!(await request.get()).exists)batch.create(request,{
        patientUid:'synthetic-patient-01',hospitalId:org,type:'general',
        state:'requested',hospitalName:'Synthetic development hospital',
        phone:'0000000000',expiresMs:now+15*60*1000,
        createdAt:require('firebase-admin/firestore').FieldValue.serverTimestamp(),synthetic:true
      });
      const bank='synthetic-dev-blood-bank';
      batch.set(db.collection('verifiedBloodBanksV1').doc(bank),{active:true,verified:true,name:'Synthetic development blood bank',cityKey:'test city',phone:'0000000000',synthetic:true});
      for(const group of ['A+','A-','B+','B-','AB+','AB-','O+','O-']){
        for(const component of ['redCells','platelets','plasma','wholeBlood']){
          const ref=db.collection('bloodBankReportedStockV1').doc(bank+'_'+group.replace('+','pos').replace('-','neg')+'_'+component);
          if(!(await ref.get()).exists)batch.create(ref,{organizationId:bank,group,component,units:0,version:1,updatedMs:now,synthetic:true});
        }
      }
    }
    batch.set(lifecycle,{closed:false,lastRenewedMs:now});
    await batch.commit();
    process.stdout.write('LOCAL EMULATOR ONLY\nEmail: '+email+'\n'+
      (password?'Password: '+password+'\n':'Password unchanged.\n')+
      'Account reusable during development. Test grant expires in 8 hours; renew when needed. Production MFA remains enforced.\n');
  }finally{await db.terminate();await deleteApp(app);}
}
main().catch(e=>{process.stderr.write('Local setup failed: '+(e.code||e.message)+'\n');process.exitCode=1;});
