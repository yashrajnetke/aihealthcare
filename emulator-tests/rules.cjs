const assert = require('node:assert/strict');
const {test,before,after} = require('node:test');
const {readFileSync} = require('node:fs');
const {resolve} = require('node:path');
const {initializeTestEnvironment,assertSucceeds,assertFails} = require('@firebase/rules-unit-testing');
const {doc,collection,getDoc,getDocs,setDoc,updateDoc,deleteDoc,query,limit,where,orderBy,startAfter,writeBatch,serverTimestamp,Timestamp} = require('firebase/firestore');
const {projectId,requireLocalEmulator} = require('./guard.cjs');
let env;
before(async () => {
  const [host,port] = requireLocalEmulator().split(':');
  env = await initializeTestEnvironment({projectId,firestore:{host,port:Number(port),
    rules:readFileSync(resolve(__dirname,'../firestore.rules'),'utf8')}});
  await env.clearFirestore();
});
after(async () => { if (env) await env.cleanup(); });
const db = uid => uid ? env.authenticatedContext(uid,{email_verified:true}).firestore() : env.unauthenticatedContext().firestore();

test('only owner can read or change personal profile data', async () => {
  const path = 'users/alice';
  await assertSucceeds(setDoc(doc(db('alice'),path),{example:true}));
  await assertSucceeds(getDoc(doc(db('alice'),path)));
  await assertFails(getDoc(doc(db('bob'),path)));
  await assertFails(getDoc(doc(db(null),path)));
  await assertFails(updateDoc(doc(db('bob'),path),{example:false}));
  await assertFails(deleteDoc(doc(db('bob'),path)));
});
test('donations preserve provenance and owner isolation', async () => {
  const path = 'users/alice/donations/d1';
  const record = {hospital:'Test blood bank',bloodGroup:'O+',donationDate:Timestamp.fromMillis(Date.now()-86400000),
    source:'self-reported',createdAt:serverTimestamp()};
  const alice = doc(db('alice'),path), bob = doc(db('bob'),path);
  await assertFails(setDoc(bob,record));
  await assertFails(setDoc(doc(db(null),path),record));
  await assertFails(setDoc(alice,{...record,source:'verified'}));
  await assertFails(setDoc(alice,{...record,verifiedBy:'untrusted'}));
  await assertFails(setDoc(alice,{...record,createdAt:Timestamp.fromMillis(1000)}));
  await assertSucceeds(setDoc(alice,record));
  await assertSucceeds(getDoc(alice));
  await assertFails(getDoc(bob));
  await assertFails(getDoc(doc(db(null),path)));
  await assertFails(updateDoc(bob,{hospital:'Other'}));
  await assertFails(deleteDoc(bob));
  await assertFails(updateDoc(alice,{source:'verified'}));
  await assertFails(updateDoc(alice,{verifiedBy:'untrusted'}));
  await assertFails(updateDoc(alice,{createdAt:serverTimestamp()}));
  await assertSucceeds(updateDoc(alice,{hospital:'Updated test blood bank'}));
  await assertSucceeds(deleteDoc(alice));

  for (const [id, data] of [['legacy',{hospital:'Legacy'}],['official',{hospital:'Official',source:'verified'}]]) {
    const existing = 'users/alice/donations/' + id;
    await env.withSecurityRulesDisabled(async ctx => {
      await setDoc(doc(ctx.firestore(),existing),data);
    });
    const own = doc(db('alice'),existing);
    await assertSucceeds(getDoc(own));
    await assertFails(getDoc(doc(db('bob'),existing)));
    await assertFails(updateDoc(own,{hospital:'Changed'}));
    await assertFails(setDoc(own,record));
    await assertFails(deleteDoc(own));
  }
});
test('donation writes validate fields without losing legacy read or delete access', async () => {
  const path = 'users/alice/donations/validated';
  const record = {hospital:'Test blood bank',bloodGroup:'O+',donationDate:Timestamp.fromMillis(Date.now()-86400000),
    source:'self-reported',createdAt:serverTimestamp()};
  const ref = doc(db('alice'),path);
  const invalid = [
    {hospital:''},{hospital:'   '},{hospital:42},{hospital:'x'.repeat(151)},
    {bloodGroup:'invalid'},{bloodGroup:null},{donationDate:'yesterday'},
    {donationDate:Timestamp.fromMillis(Date.now()+86400000)},
    {donationDate:Timestamp.fromDate(new Date('1890-01-01T00:00:00Z'))}
  ];
  for (const fields of invalid) await assertFails(setDoc(ref,{...record,...fields}));
  await assertSucceeds(setDoc(ref,record));
  for (const fields of invalid) await assertFails(updateDoc(ref,fields));
  await assertSucceeds(updateDoc(ref,{hospital:'Updated blood bank',bloodGroup:'AB-'}));
  await assertSucceeds(deleteDoc(ref));
  await env.withSecurityRulesDisabled(async ctx => {
    await setDoc(doc(ctx.firestore(),path),{hospital:'Legacy',source:'self-reported'});
  });
  await assertSucceeds(getDoc(ref));
  await assertSucceeds(deleteDoc(ref));
});
test('visit history enforces owner, source, timestamp and allowed fields', async () => {
  const path = 'users/alice/visitHistoryV1/v1';
  const visit = {facility:'Test clinic',city:'Test city',visitType:'Check-up',
    visitedOn:Timestamp.fromMillis(Date.now()-86400000),source:'self-reported',
    createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
  await assertFails(setDoc(doc(db('bob'),path),visit));
  await assertFails(setDoc(doc(db('alice'),path),{...visit,source:'official'}));
  await assertFails(setDoc(doc(db('alice'),path),{...visit,extra:'not allowed'}));
  await assertFails(setDoc(doc(db('alice'),path),{...visit,visitedOn:Timestamp.fromMillis(Date.now()+86400000)}));
  await assertSucceeds(setDoc(doc(db('alice'),path),visit));
  await assertFails(getDoc(doc(db('bob'),path)));
  await assertSucceeds(updateDoc(doc(db('alice'),path),{city:'Another test city',updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(doc(db('alice'),path),{createdAt:serverTimestamp(),updatedAt:serverTimestamp()}));
  await assertSucceeds(deleteDoc(doc(db('alice'),path)));
});
test('blood requests remain private drafts, never sent by direct client write', async () => {
  const path='users/alice/bloodRequestDraftsV1/r1';
  const draft={hospital:'Test clinic',cityKey:'test city',bloodGroup:'A+',units:1,state:'notSent',createdAt:serverTimestamp()};
  await assertFails(setDoc(doc(db('alice'),path),{...draft,state:'sent'}));
  await assertFails(setDoc(doc(db('alice'),path),{...draft,units:21}));
  await assertFails(setDoc(doc(db('bob'),path),draft));
  await assertSucceeds(setDoc(doc(db('alice'),path),draft));
  await assertFails(getDoc(doc(db('bob'),path)));
  await assertFails(updateDoc(doc(db('alice'),path),{state:'sent'}));
});
test('donor search is authenticated and bounded; private fields cannot be published', async () => {
  const path='donorAvailabilityV1/alice';
  const value={cityKey:'test city',bloodGroup:'O+',updatedAt:serverTimestamp()};
  await assertFails(setDoc(doc(db('alice'),path),{...value,phone:'not allowed'}));
  await assertFails(setDoc(doc(db('bob'),path),value));
  await assertSucceeds(setDoc(doc(db('alice'),path),value));
  await assertFails(getDoc(doc(db('bob'),path)));
  await assertFails(getDocs(query(collection(db(null),'donorAvailabilityV1'),limit(10))));
  await assertFails(getDocs(collection(db('bob'),'donorAvailabilityV1')));
  await assertFails(getDocs(query(collection(db('bob'),'donorAvailabilityV1'),limit(51))));
  await assertSucceeds(getDocs(query(collection(db('bob'),'donorAvailabilityV1'),limit(50))));
});
test('all appointment and quota collections are server-only including own inbox', async () => {
  const paths=['appointmentProvidersV1/alice','appointmentSlotsV1/s1','appointmentRequestsV1/r1',
    'appointmentInboxV1/alice/events/r1_requested','internalAppointmentQuotaV1/alice','internalAiQuotaV1/user_alice'];
  await env.withSecurityRulesDisabled(async ctx=>{
    for(const path of paths) await setDoc(doc(ctx.firestore(),path),{example:true});
  });
  for(const path of paths) {
    for(const uid of ['alice','bob',null]) {
      await assertFails(getDoc(doc(db(uid),path)));
      await assertFails(setDoc(doc(db(uid),path),{example:false}));
      await assertFails(deleteDoc(doc(db(uid),path)));
    }
  }
});

test('community blood feeds are owner-only and cannot be forged by clients', async () => {
  for (const name of ['communityRequestsV1','bloodInvitationsV1']){
    const path='users/blood_owner/'+name+'/example';
    await env.withSecurityRulesDisabled(ctx=>setDoc(doc(ctx.firestore(),path),{state:'open'}));
    const good=env.authenticatedContext('blood_owner',{email_verified:true}).firestore();
    const other=env.authenticatedContext('blood_other',{email_verified:true}).firestore();
    await assertSucceeds(getDoc(doc(good,path)));
    await assertFails(getDoc(doc(other,path)));await assertFails(getDoc(doc(db(null),path)));
    await assertFails(getDoc(doc(env.authenticatedContext('blood_owner',{email_verified:false}).firestore(),path)));
    await assertFails(updateDoc(doc(good,path),{state:'accepted'}));
    await assertFails(deleteDoc(doc(good,path)));
  }
});

test('location requires explicit viewer, finite coordinates, immutable expiry and owner revocation',async()=>{
 const owner=db('loc_owner'),viewer=db('loc_viewer'),other=db('loc_other'),path='safetySharesV1/loc_owner';
 const fix={viewer:'loc_viewer',lat:19.0,lng:75.0,startedAt:serverTimestamp(),updatedAt:serverTimestamp(),expiresAt:Timestamp.fromMillis(Date.now()+800000)};
 await assertFails(setDoc(doc(owner,path),{...fix,lat:91}));
 await assertFails(setDoc(doc(owner,path),{...fix,expiresAt:Timestamp.fromMillis(Date.now()+3600000)}));
 await assertSucceeds(setDoc(doc(owner,path),fix));await assertSucceeds(getDoc(doc(viewer,path)));
 await assertFails(getDoc(doc(other,path)));await assertFails(getDocs(collection(viewer,'safetySharesV1')));
 await assertFails(updateDoc(doc(owner,path),{viewer:'loc_other',updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(doc(viewer,path),{lat:22,updatedAt:serverTimestamp()}));
 await assertSucceeds(updateDoc(doc(owner,path),{lat:20,updatedAt:serverTimestamp()}));
 await assertSucceeds(deleteDoc(doc(owner,path)));await assertFails(getDoc(doc(viewer,path)));
});

test('Spark care plans are private, verified, bounded, immutable and consented',async()=>{
  const owner=db('spark_owner'), other=db('spark_other');
  const unverified=env.authenticatedContext('spark_owner',{email_verified:false}).firestore();
  const base='users/spark_owner/sparkPrivateCarePlansV1';
  const path=base+'/'+ 'a'.repeat(48);
  const record={kind:'bloodCare',role:'family',label:'Family member 1',
    dates:['2027-01-01','2027-01-08'],consent:true,createdAt:serverTimestamp()};
  const own=doc(owner,path);
  for(const patch of [
    {role:'doctor'},{kind:'unknown'},{label:''},{label:'   '},{label:'x'.repeat(41)},
    {role:'self'},{dates:[]},{dates:['2027-13-01']},{dates:[42]},
    {dates:['2027-01-01','2027-01-01']},{dates:Array(13).fill('2027-01-01')},
    {consent:false},{provider:'not permitted'},{createdAt:Timestamp.fromMillis(1)}
  ]) await assertFails(setDoc(own,{...record,...patch}));
  await assertFails(setDoc(doc(owner,base+'/bad-id'),record));
  await assertFails(setDoc(doc(other,path),record));
  await assertFails(setDoc(doc(unverified,path),record));
  await assertFails(setDoc(doc(db(null),path),record));
  await assertSucceeds(setDoc(own,record));
  await assertSucceeds(getDoc(own));
  await assertFails(getDoc(doc(other,path)));
  await assertFails(getDoc(doc(unverified,path)));
  await assertFails(getDoc(doc(db(null),path)));
  await assertSucceeds(getDocs(query(collection(owner,base),limit(100))));
  await assertFails(getDocs(query(collection(owner,base),limit(101))));
  await assertFails(getDocs(collection(owner,base)));
  await assertFails(getDocs(query(collection(other,base),limit(100))));
  await assertFails(updateDoc(own,{label:'Changed'}));
  await assertFails(deleteDoc(doc(other,path)));
  await assertSucceeds(deleteDoc(own));
  await assertSucceeds(deleteDoc(own)); // retry remains harmless
});

test('Spark prescription records cannot forge clinical provenance or expose another account',async()=>{
  const owner=db('rx_owner'),other=db('rx_other');
  const unverified=env.authenticatedContext('rx_owner',{email_verified:false}).firestore();
  const base='users/rx_owner/sparkPrescriptionRecordsV1',path=base+'/'+ 'a'.repeat(48);
  const value={title:'Synthetic record',instructions:'Example only',prescribedOn:'2026-12-01',
    source:'self-reported',consent:true,createdAt:serverTimestamp()};
  const own=doc(owner,path);
  for(const patch of [{title:''},{title:'   '},{title:'a'.repeat(121)},{instructions:'x'.repeat(501)},
    {prescribedOn:'2026-13-01'},{source:'clinician'},{consent:false},{doctorUid:'untrusted'},
    {createdAt:Timestamp.fromMillis(1)}])await assertFails(setDoc(own,{...value,...patch}));
  await assertFails(setDoc(doc(owner,base+'/invalid'),value));
  await assertFails(setDoc(doc(other,path),value));
  await assertFails(setDoc(doc(unverified,path),value));
  await assertFails(setDoc(doc(db(null),path),value));
  await assertSucceeds(setDoc(own,value));
  await assertSucceeds(getDoc(own));
  await assertFails(getDoc(doc(other,path)));
  await assertFails(getDoc(doc(unverified,path)));
  await assertFails(getDoc(doc(db(null),path)));
  await assertSucceeds(getDocs(query(collection(owner,base),limit(100))));
  await assertFails(getDocs(query(collection(owner,base),limit(101))));
  await assertFails(getDocs(query(collection(other,base),limit(100))));
  await assertFails(updateDoc(own,{source:'clinician'}));
  await assertFails(updateDoc(own,{instructions:'Changed'}));
  await assertFails(deleteDoc(doc(other,path)));
  await assertSucceeds(deleteDoc(own));
});

test('Spark bank review requires verified bank, verified patient and fresh authorized TOTP staff',async()=>{
  const bank='spark_test_bank',otherBank='spark_test_other';
  const base='sparkBankDirectoryV1/'+bank, path=base+'/reviews/spark_patient';
  const now=Date.now(), authTime=Math.floor(now/1000)-10;
  await env.withSecurityRulesDisabled(async ctx=>{
    const d=ctx.firestore();
    for(const id of [bank,otherBank]){
      await setDoc(doc(d,'sparkBankDirectoryV1/'+id),{active:true,name:'Synthetic bank'});
      await setDoc(doc(d,'verifiedBloodBanksV1/'+id),{active:true,verified:true});
    }
    for(const [u,org,until] of [['spark_staff',bank,now+3600000],['spark_other_staff',otherBank,now+3600000],['spark_expired_staff',bank,now-1000]]){
      await setDoc(doc(d,'masterProviderMembersV1/'+u),{active:true,role:'bloodBank',duty:'stockManager',organizationId:org,accessUntilMs:until,minAuthTime:authTime-10});
    }
  });
  const staff=(u,second='totp',at=authTime)=>env.authenticatedContext(u,{email_verified:true,auth_time:at,firebase:{sign_in_second_factor:second}}).firestore();
  const patient=db('spark_patient'), stranger=db('spark_stranger'), authorizedStaff=staff('spark_staff');
  const value={bloodGroup:'O+',component:'redCells',units:2,consent:true,state:'requested',createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
  const own=doc(patient,path);
  await assertSucceeds(getDoc(doc(patient,base)));
  await assertFails(setDoc(doc(patient,base),{active:true}));
  await assertFails(setDoc(doc(stranger,path),value));
  await assertFails(setDoc(doc(patient,'sparkBankDirectoryV1/missing/reviews/spark_patient'),value));
  await assertFails(setDoc(own,{...value,state:'acknowledged'}));
  await assertFails(setDoc(own,{...value,units:21}));
  await assertFails(setDoc(own,{...value,consent:false}));
  await assertSucceeds(setDoc(own,value));
  await assertSucceeds(getDoc(own));
  await assertFails(getDoc(doc(stranger,path)));
  await assertFails(getDoc(doc(staff('spark_other_staff'),path)));
  await assertFails(getDoc(doc(staff('spark_expired_staff'),path)));
  await assertFails(getDoc(doc(staff('spark_staff','sms'),path)));
  await assertFails(getDoc(doc(staff('spark_staff','totp',authTime-30000),path)));
  await assertFails(getDocs(query(collection(patient,base+'/reviews'),limit(50))));
  await assertSucceeds(getDocs(query(collection(authorizedStaff,base+'/reviews'),limit(50))));
  await assertFails(getDocs(query(collection(authorizedStaff,base+'/reviews'),limit(51))));
  await assertFails(updateDoc(own,{state:'acknowledged',updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(doc(authorizedStaff,path),{state:'acknowledged',units:5,updatedAt:serverTimestamp()}));
  await assertSucceeds(updateDoc(doc(authorizedStaff,path),{state:'acknowledged',updatedAt:serverTimestamp()}));
  await assertSucceeds(getDoc(own));
  await assertSucceeds(updateDoc(own,{state:'canceled',updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(doc(authorizedStaff,path),{state:'closed',updatedAt:serverTimestamp()}));
  await assertFails(deleteDoc(own));
});

test('Spark Plus pages actionable requests separately from terminal history',async()=>{
  const bank='spark_paged_bank', staffUid='spark_paging_staff';
  const base='sparkBankDirectoryV1/'+bank, path=base+'/reviews';
  const now=Date.now(), authTime=Math.floor(now/1000)-30;
  const shape={bloodGroup:'B-',component:'redCells',units:2,consent:true};
  const createdAt=Timestamp.fromMillis(now-120000);
  const updatedAt=Timestamp.fromMillis(now-60000);
  const makeId=(prefix,i)=>prefix+String(i).padStart(2,'0');
  const staff=env.authenticatedContext(staffUid,{email_verified:true,auth_time:authTime,
    firebase:{sign_in_second_factor:'totp'}}).firestore();
  const newestId='zz_newest_patient';
  const record=collection(staff,path);
  await env.withSecurityRulesDisabled(async context=>{
    const admin=context.firestore(), batch=writeBatch(admin);
    batch.set(doc(admin,base),{active:true,name:'Synthetic queue bank'});
    batch.set(doc(admin,'verifiedBloodBanksV1/'+bank),{active:true,verified:true});
    batch.set(doc(admin,'masterProviderMembersV1/'+staffUid),{
      active:true,role:'bloodBank',duty:'stockManager',organizationId:bank,
      accessUntilMs:now+3600000,minAuthTime:authTime-1});
    for(let i=0;i<55;i++){
      // The oldest UIDs were all terminal and crowded the previous query.
      batch.set(doc(admin,path,makeId('aa_history_',i)),{
        ...shape,state:['canceled','closed','declined'][i%3],createdAt,updatedAt});
      batch.set(doc(admin,path,makeId('bb_active_',i)),{
        ...shape,state:i%2===0?'requested':'acknowledged',createdAt,updatedAt});
    }
    await batch.commit();
  });
  await assertSucceeds(setDoc(doc(db(newestId),path,newestId),{
    ...shape,state:'requested',createdAt:serverTimestamp(),updatedAt:serverTimestamp()}));
  const oldPage=await assertSucceeds(getDocs(query(record,limit(50))));
  assert.equal(oldPage.size,50);
  assert.ok(oldPage.docs.every(row=>row.id.startsWith('aa_history_')));
  const pageSize=25, active=['requested','acknowledged'], history=['declined','closed','canceled'];
  const page=(states,field,cursor)=>getDocs(query(record,
    where('state','in',states),orderBy(field,'desc'),
    ...(cursor?[startAfter(cursor)]:[]),limit(pageSize+1)));
  async function readPages(states,field){
    const ids=[], counts=[];
    let cursor;
    for(let i=0;i<4;i++){
      const batch=await assertSucceeds(page(states,field,cursor));
      assert.ok(batch.docs.every(row=>states.includes(row.get('state'))));
      const shown=batch.docs.slice(0,pageSize);
      ids.push(...shown.map(row=>row.id));
      counts.push(shown.length);
      if(batch.size<=pageSize) return {ids,counts};
      cursor=shown.at(-1);
    }
    assert.fail('Synthetic three-page queue did not terminate');
  }
  const openResult=await readPages(active,'createdAt');
  assert.deepEqual(openResult.counts,[25,25,6]);
  assert.deepEqual(openResult.ids,[newestId,...Array.from({length:55},(_,i)=>makeId('bb_active_',54-i))]);
  const past=await readPages(history,'updatedAt');
  assert.deepEqual(past.counts,[25,25,5]);
  assert.deepEqual(past.ids,Array.from({length:55},(_,i)=>makeId('aa_history_',54-i)));

  await assertSucceeds(updateDoc(doc(staff,path,newestId),{state:'declined',updatedAt:serverTimestamp()}));
  const afterClose=await assertSucceeds(page(history,'updatedAt'));
  assert.equal(afterClose.docs[0].id,newestId);
  assert.ok(!(await assertSucceeds(page(active,'createdAt'))).docs.some(row=>row.id===newestId));
  assert.equal((await assertSucceeds(getDoc(doc(db(newestId),path,newestId)))).get('state'),'declined');

  await env.withSecurityRulesDisabled(async context=>{
    await updateDoc(doc(context.firestore(),'masterProviderMembersV1/'+staffUid),{active:false});
  });
  // Fresh server reads are denied; the device listener lifecycle is a separate gate.
  await assertFails(page(active,'createdAt'));
});
