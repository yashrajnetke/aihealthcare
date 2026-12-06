'use strict';
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {onDocumentCreated,onDocumentUpdated}=require('firebase-functions/v2/firestore');
const {FieldValue}=require('firebase-admin/firestore');
const {getMessaging}=require('firebase-admin/messaging');
const {id,GROUPS,activeFacility}=require('./blood_coordination_policy');
const {cityKey}=require('./hospital_resource_policy');
const DAY=86400000, GAP=90*DAY;
const opts={region:'us-central1',maxInstances:3};
function actor(req){
  if(!id(req.auth?.uid)||req.auth.token?.email_verified!==true) throw new HttpsError('permission-denied','Verify your account first.');
  return req.auth.uid;
}
const fail=(code,msg)=>{throw new HttpsError(code,msg);};
const isOpen=(r,now)=>r?.state==='open' && r.createdMs<=now && now<r.expiresMs;
const fresh=(listing,now)=>Number.isFinite(listing?.updatedAt?.toMillis?.()) &&
  listing.updatedAt.toMillis()<=now && listing.updatedAt.toMillis()>now-7*DAY;
const validToken=t=>typeof t==='string' && /^[A-Za-z0-9_:\-]{30,4096}$/.test(t);
const notice={title:'AI Health Care',body:'There is an update in your blood coordination inbox.'};
function communityBlood(db,send=msg=>getMessaging().send(msg)){
  const users=db.collection('users'), pref=db.collection('bloodAlertPreferencesV1'),
    devices=db.collection('privateBloodPushV1'), engagement=db.collection('privateBloodEngagementV1'), directory=db.collection('donorAvailabilityV1'), facilities=db.collection('hospitalResourceFacilitiesV1');
  const own=(u,r)=>users.doc(u).collection('communityRequestsV1').doc(r);
  const inbox=(u,r)=>users.doc(u).collection('bloodInvitationsV1').doc(r);
  const history=u=>users.doc(u).collection('donations').orderBy('donationDate','desc').limit(1);
  const callable=fn=>onCall(opts,async req=>fn(actor(req),req.data||{}));
  function recent(historySnap,now){
    if(historySnap.empty)return false;
    const ms=historySnap.docs[0].get('donationDate')?.toMillis?.();
    return !Number.isFinite(ms)||ms>now-GAP;
  }
  const listBloodFacilitiesV1=callable(async(_,d)=>{
    const key=cityKey(d.city); if(!key||key==='aurangabad')fail('invalid-argument','Specify the city and state.');
    const snap=await facilities.where('cityKey','==',key).limit(100).get();
    return {facilities:snap.docs.filter(s=>id(s.id)&&activeFacility(s.data())).map(s=>({id:s.id,name:s.get('name')}))};
  });
  const setBloodAlertsV1=callable(async(uid,d)=>{
    const ref=pref.doc(uid);
    if(d.enabled===false){await ref.delete();return {enabled:false};}
    if(d.enabled!==true||d.consent!==true)fail('invalid-argument','Review alert settings.');
    await db.runTransaction(async tx=>{
      const [ls,hs]=await Promise.all([tx.get(directory.doc(uid)),tx.get(history(uid))]);
      const l=ls.data(), now=Date.now();
      if(!fresh(l,now)||!GROUPS.includes(l.bloodGroup)||!cityKey(l.cityKey)||l.cityKey==='aurangabad'||recent(hs,now))
        fail('failed-precondition','Review your current donor listing and donation history.');
      tx.set(ref,{cityKey:l.cityKey,bloodGroup:l.bloodGroup,updatedMs:now});
    });return {enabled:true};
  });
  const getBloodAlertsV1=callable(async uid=>{
    const [p,t]=await Promise.all([pref.doc(uid).get(),devices.doc(uid).get()]);
    return {enabled:p.exists,push:t.exists};
  });
  const setBloodPushV1=callable(async(uid,d)=>{
    const ref=devices.doc(uid);
    if(d.enabled===false){await ref.delete();return {enabled:false};}
    if((d.consent!==true&&d.refresh!==true)||!validToken(d.token)||!id(d.installation))fail('invalid-argument','Invalid notification settings.');
    await db.runTransaction(async tx=>{
      const old=await tx.get(ref);
      if(d.refresh===true&&(!old.exists||old.get('installation')!==d.installation))fail('failed-precondition','Review notification settings.');
      tx.set(ref,{token:d.token,installation:d.installation});
    });return {enabled:true};
  });
  const createCommunityBloodV1=callable(async(uid,d)=>{
    if(!/^[a-f0-9]{48}$/.test(typeof d.requestId==='string'?d.requestId:'')||!id(d.facilityId)||!GROUPS.includes(d.group)||
      !Number.isInteger(d.units)||d.units<1||d.units>20||!['routine','urgent'].includes(d.urgency)||d.consent!==true)
      fail('invalid-argument','Review the blood request.');
    const ref=own(uid,d.requestId),quota=db.collection('communityBloodQuotaV1').doc(uid);
    return db.runTransaction(async tx=>{
      const [existing,fs,q]=await Promise.all([tx.get(ref),tx.get(facilities.doc(d.facilityId)),tx.get(quota)]);
      const old=existing.data(),f=fs.data(),now=Date.now();
      if(old){
        if(old.facilityId!==d.facilityId||old.group!==d.group||old.units!==d.units||old.urgency!==d.urgency)
          fail('already-exists','Request already used.');
        return {id:ref.id};
      }
      if(!activeFacility(f))fail('failed-precondition','Facility unavailable.');
      if(q.exists&&now-q.get('lastMs')<30*60000)fail('resource-exhausted','Please wait 30 minutes between requests.');
      tx.create(ref,{facilityId:d.facilityId,hospital:f.name,cityKey:f.cityKey,group:d.group,units:d.units,urgency:d.urgency,
        state:'open',createdMs:now,expiresMs:now+DAY,invited:0,accepted:0,declined:0,matching:'pending'});
      tx.set(quota,{lastMs:now});return {id:ref.id};
    });
  });
  const closeCommunityBloodV1=callable(async(uid,d)=>{
    if(!id(d.requestId))fail('invalid-argument','Invalid request.');
    await db.runTransaction(async tx=>{
      const ref=own(uid,d.requestId),r=(await tx.get(ref)).data();
      if(!r)fail('not-found','Request unavailable.');
      if(r.state==='open')tx.update(ref,{state:'closed'});
    });return {state:'closed'};
  });
  // The invite identifier is shared by the two participants only. No patient
  // identifiers, precise locations, donor names or phone numbers are disclosed.
  const inviteKey=(uid,rid)=>require('node:crypto').createHash('sha256').update(JSON.stringify([uid,rid])).digest('hex');
  const links=db.collection('internalBloodInviteLinksV1');
  async function invite(uid,rid,donor){
    if(uid===donor)return;
    const key=inviteKey(uid,rid),ref=own(uid,rid),item=inbox(donor,key);
    await db.runTransaction(async tx=>{
      const cooldown=db.collection('privateBloodInvitationCooldownV1').doc(donor);
      const [rs,ps,ls,hs,old,eng,last]=await Promise.all([tx.get(ref),tx.get(pref.doc(donor)),tx.get(directory.doc(donor)),tx.get(history(donor)),tx.get(item),tx.get(engagement.doc(donor)),tx.get(cooldown)]);
      const r=rs.data(),p=ps.data(),l=ls.data(),now=Date.now();
      if((last.exists&&now-last.get('atMs')<30*60000)||(eng.data()?.untilMs>now)||old.exists||!isOpen(r,now)||!p||!fresh(l,now)||p.cityKey!==r.cityKey||p.bloodGroup!==r.group||
         l.cityKey!==r.cityKey||l.bloodGroup!==r.group||recent(hs,now))return;
      tx.set(cooldown,{atMs:now});
      tx.set(links.doc(key),{uid,rid});
      tx.set(ref.collection('invitees').doc(donor),{invited:true});
      tx.create(item,{hospital:r.hospital,cityKey:r.cityKey,group:r.group,units:r.units,urgency:r.urgency,
        createdMs:r.createdMs,expiresMs:r.expiresMs,state:'pending'});
      tx.update(ref,{invited:FieldValue.increment(1)});
    });
  }
  async function distribute(uid,rid){
    const ref=own(uid,rid),r=(await ref.get()).data();
    if(!isOpen(r,Date.now()))return;
    // Bounded invitations per request. Only explicit opt-ins are considered.
    const snap=await pref.where('cityKey','==',r.cityKey).where('bloodGroup','==',r.group).limit(51).get();
    for(let i=0;i<Math.min(50,snap.size);i+=5){
      await Promise.all(snap.docs.slice(i,Math.min(i+5,50)).map(s=>invite(uid,rid,s.id)));
    }
    await ref.update({matching:snap.size>50?'limited':'finished'});
  }
  const respondCommunityBloodV1=callable(async(uid,d)=>{
    if(!id(d.inviteId)||!['accepted','declined'].includes(d.state))fail('invalid-argument','Select a response.');
    const item=inbox(uid,d.inviteId);
    return db.runTransaction(async tx=>{
      const [old,link]=await Promise.all([tx.get(item),tx.get(links.doc(d.inviteId))]);
      if(!old.exists||!link.exists)fail('not-found','Invitation unavailable.');
      const {uid:owner,rid}=link.data(),ref=own(owner,rid);
      const r=(await tx.get(ref)).data(),now=Date.now();
      if(!isOpen(r,now))fail('failed-precondition','This request has closed or expired.');
      const engaged=engagement.doc(uid), current=(await tx.get(engaged)).data();
      const prev=old.get('state');
      if(prev===d.state)return {state:prev};
      if(d.state==='accepted'){
        const [ls,hs,p]=await Promise.all([tx.get(directory.doc(uid)),tx.get(history(uid)),tx.get(pref.doc(uid))]);
        const l=ls.data();
        if(!fresh(l,now)||l.cityKey!==r.cityKey||l.bloodGroup!==r.group||!p.exists||recent(hs,now))
          fail('failed-precondition','Availability changed.');
      }
      if(d.state==='accepted'){
        if(current?.untilMs>now&&current.key!==item.id)fail('failed-precondition','Another volunteer offer is active.');
        tx.set(engaged,{key:item.id,untilMs:r.expiresMs});
      }else if(current?.key===item.id){tx.delete(engaged);}
      const counts={[d.state]:FieldValue.increment(1)};
      if(prev!=='pending')counts[prev]=FieldValue.increment(-1);
      tx.update(ref,counts);tx.update(item,{state:d.state});
      return {state:d.state};
    });
  });
  async function pushInvite(uid,key){
    const [ps,ls,item,link,ds]=await Promise.all([pref.doc(uid).get(),directory.doc(uid).get(),inbox(uid,key).get(),links.doc(key).get(),devices.doc(uid).get()]);
    const token=ds.data()?.token,l=ls.data(),i=item.data();
    if(!ps.exists||!validToken(token)||!fresh(l,Date.now())||!i||l.cityKey!==i.cityKey||l.bloodGroup!==i.group||i.state!=='pending'||!link.exists)return;
    if(!isOpen((await own(link.get('uid'),link.get('rid')).get()).data(),Date.now()))return;
    const ttl=Math.max(0,Math.min(1800000,i.expiresMs-Date.now()));
    try{await send({token,notification:notice,android:{priority:i.urgency==='urgent'?'high':'normal',ttl,notification:{tag:key}},data:{screen:'bloodInbox'}});}
    catch(e){
      if(!['messaging/invalid-registration-token','messaging/registration-token-not-registered'].includes(e.code))throw e;
      await db.runTransaction(async tx=>{const ref=devices.doc(uid);if((await tx.get(ref)).data()?.token===token)tx.delete(ref);});
    }
  }
  async function updateOwner(uid,rid,before,after){
    const key=inviteKey(uid,rid);
    if(before.state==='open'&&after.state==='closed'){
      const entries=await own(uid,rid).collection('invitees').get();
      for(const row of entries.docs){
        await db.runTransaction(async tx=>{
          const eng=engagement.doc(row.id), current=(await tx.get(eng)).data();
          if(current?.key===key)tx.delete(eng);
          tx.set(inbox(row.id,key),{closed:true},{merge:true});
        });
      }
    }
    if(after.state!=='open'||(before.accepted===after.accepted&&before.declined===after.declined))return;
    const token=(await devices.doc(uid).get()).data()?.token;
    if(validToken(token)){
      try{await send({token,notification:notice,android:{ttl:1800000,notification:{tag:key}},data:{screen:'bloodRequests'}});}
      catch(e){if(!['messaging/invalid-registration-token','messaging/registration-token-not-registered'].includes(e.code))throw e;}
    }
  }
  return {api:{setBloodPushV1,listBloodFacilitiesV1,setBloodAlertsV1,getBloodAlertsV1,createCommunityBloodV1,closeCommunityBloodV1,respondCommunityBloodV1,
    updateCommunityBloodOwnerV1:onDocumentUpdated({...opts,retry:true,document:'users/{uid}/communityRequestsV1/{rid}'},e=>updateOwner(e.params.uid,e.params.rid,e.data.before.data(),e.data.after.data())),
    distributeCommunityBloodV1:onDocumentCreated({...opts,retry:true,document:'users/{uid}/communityRequestsV1/{rid}'},e=>distribute(e.params.uid,e.params.rid)),
    notifyBloodInviteV1:onDocumentCreated({...opts,retry:true,document:'users/{uid}/bloodInvitationsV1/{key}'},e=>pushInvite(e.params.uid,e.params.key))},distribute,pushInvite,updateOwner};
}
module.exports={communityBlood,isOpen,fresh,validToken};
