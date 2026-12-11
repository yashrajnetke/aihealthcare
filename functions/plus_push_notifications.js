// Opt-in generic push alerts. No patient identity, clinical detail or request ID in payload.
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {onDocumentCreated,onDocumentUpdated}=require('firebase-functions/v2/firestore');
const {getMessaging}=require('firebase-admin/messaging');
const {createHash}=require('node:crypto');
const p=require('./plus_access_policy');
const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
const days=7*86400000;
const validToken=t=>typeof t==='string'&&t.length>=20&&t.length<=4096&&!/[^A-Za-z0-9_:.\-]/.test(t);
const futureExpiry=(value,now)=>Number.isSafeInteger(value)&&value>now;
const activeDevice=(d,uid,now)=>d?.uid===uid&&d.enabled===true&&futureExpiry(d.expiresMs,now)&&validToken(d.token);
const hash=t=>createHash('sha256').update(t).digest('hex');
module.exports=function(db,messaging=()=>getMessaging()){
  const devices=db.collection('notificationDevicesV1');
  const actor=req=>{if(!p.id(req?.auth?.uid)||req.auth.token?.email_verified!==true)throw new HttpsError('permission-denied','Verified email required.');return req.auth.uid;};
  const registerNotificationDeviceV1=onCall(opts,async req=>{
    const uid=actor(req),{token,consent}=req.data??{};
    if(!validToken(token)||consent!==true)throw new HttpsError('invalid-argument','Device token and opt-in required.');
    const ref=devices.doc(hash(token));
    return db.runTransaction(async tx=>{
      const own=await tx.get(devices.where('uid','==',uid).limit(11));
      const now=Date.now(),active=own.docs.filter(d=>d.data().expiresMs>now);
      if(active.length>=10&&!active.some(d=>d.id===ref.id))throw new HttpsError('resource-exhausted','Device limit reached.');
      for(const d of own.docs)if(d.id!==ref.id&&d.data().expiresMs<=now)tx.delete(d.ref);
      tx.set(ref,{uid,token,enabled:true,expiresMs:Date.now()+days});
      return {enabled:true};
    });
  });
  const unregisterNotificationDeviceV1=onCall(opts,async req=>{
    const uid=actor(req),token=req.data?.token;
    if(!validToken(token))throw new HttpsError('invalid-argument','Device token required.');
    const ref=devices.doc(hash(token));
    return db.runTransaction(async tx=>{
      const old=(await tx.get(ref)).data();
      if(old?.uid===uid)tx.delete(ref);
      return {enabled:false};
    });
  });
  async function notify(uid){
    if(!p.id(uid))return;
    const snap=await devices.where('uid','==',uid).limit(10).get(),now=Date.now();
    const rows=snap.docs.filter(d=>activeDevice(d.data(),uid,now));
    for(const doc of rows){
      // Recheck ownership to avoid sending after token reassignment. Generic payload limits residual race exposure.
      const current=(await doc.ref.get()).data();
      if(!activeDevice(current,uid,Date.now()))continue;
      try{await messaging().send({token:current.token,notification:{title:'AI Health Care',body:'Open the app to check your latest updates.'},android:{collapseKey:'aihc_updates',notification:{tag:'aihc_updates',visibility:'private'},ttl:300000}});}
      catch(e){
        if(['messaging/registration-token-not-registered','messaging/invalid-registration-token'].includes(e.code)){
          await db.runTransaction(async tx=>{const last=(await tx.get(doc.ref)).data();if(last?.uid===uid&&last.token===current.token&&last.expiresMs===current.expiresMs)tx.delete(doc.ref);});
        }
        // No token or medical details logged; push is best effort, server record remains authoritative.
      }
    }
  }
  async function notifyOrganization(org,role,duty){
    if(!p.id(org))return;
    const s=await db.collection('masterProviderMembersV1').where('organizationId','==',org).limit(50).get();
    for(const doc of s.docs){const m=doc.data();if(m?.organizationId===org&&m.active===true&&m.role===role&&m.duty===duty&&futureExpiry(m.accessUntilMs,Date.now()))await notify(doc.id);}
  }
  const appointmentUpdatePushV1=onDocumentCreated({document:'appointmentInboxV1/{uid}/events/{eventId}',region:'us-central1',maxInstances:2},e=>notify(e.params.uid));
  const clinicalRecordPushV1=onDocumentCreated({document:'appointmentClinicalRecordsV1/{appointmentId}/records/{recordId}',region:'us-central1',maxInstances:2},async e=>{
    const r=(await db.collection('appointmentClinicalRecordsV1').doc(e.params.appointmentId).get()).data();
    if(r)await notify(r.patientUid);
  });
  const bedRequestPushV1=onDocumentCreated({document:'hospitalBedRequestsV1/{id}',region:'us-central1',maxInstances:2},async e=>{const r=e.data?.data();if(r?.state==='requested')await notifyOrganization(r.hospitalId,'hospital','bedManager');});
  const bedStatusPushV1=onDocumentUpdated({document:'hospitalBedRequestsV1/{id}',region:'us-central1',maxInstances:2},async e=>{const a=e.data?.after.data(),b=e.data?.before.data();if(a&&a.state!==b?.state)await notify(a.patientUid);});
  const bloodRequestPushV1=onDocumentCreated({document:'directedBloodRequestsV1/{id}',region:'us-central1',maxInstances:2},async e=>{const r=e.data?.data();if(r?.state==='requested')await notifyOrganization(r.organizationId,'bloodBank','stockManager');});
  const bloodStatusPushV1=onDocumentUpdated({document:'directedBloodRequestsV1/{id}',region:'us-central1',maxInstances:2},async e=>{const a=e.data?.after.data(),b=e.data?.before.data();if(a&&a.state!==b?.state)await notify(a.patientUid);});
  return {registerNotificationDeviceV1,unregisterNotificationDeviceV1,appointmentUpdatePushV1,clinicalRecordPushV1,bedRequestPushV1,bedStatusPushV1,bloodRequestPushV1,bloodStatusPushV1};
};
