// Consent-bound administrative communication. Not a monitored emergency or diagnostic service.
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {FieldValue}=require('firebase-admin/firestore');
const {createHash}=require('node:crypto');
const p=require('./plus_access_policy');
const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
const deny=()=>new HttpsError('permission-denied','Conversation unavailable.');
const invalid=()=>new HttpsError('invalid-argument','Invalid message or consent.');
const topics={
  patient:['Please confirm the appointment location.','Please confirm appointment preparation instructions through your clinic.','I need help rescheduling.','Thank you.'],
  doctor:['Please contact the clinic to confirm appointment details.','Please contact the clinic for preparation instructions.','Please contact the clinic to discuss rescheduling.','Thank you.']
};
// Stored documents are not trusted merely because the write path uses an allowlist.
function projectMessage(doc,now){
  const v=doc.data();
  if(typeof doc.id!=='string'||doc.id.length!==64||/[^a-f0-9]/.test(doc.id)||
    !v||(v.role!=='patient'&&v.role!=='doctor')||!topics[v.role].includes(v.text)||
    !Number.isSafeInteger(v.sequence)||v.sequence<1||v.sequence>50||
    !Number.isSafeInteger(v.createdMs)||v.createdMs<=0||v.createdMs>now)return null;
  return {id:doc.id,sequence:v.sequence,role:v.role,text:v.text,createdMs:v.createdMs};
}
module.exports=function(db){
  const threads=db.collection('appointmentCommunicationV1'),requests=db.collection('appointmentRequestsV1'),slots=db.collection('appointmentSlotsV1');
  const actor=req=>{if(!p.id(req?.auth?.uid)||req.auth.token?.email_verified!==true)throw deny();return req.auth.uid;};
  async function context(req,tx,{write=false,close=false}={}){
    const uid=actor(req),id=req.data?.appointmentId;
    if(!p.id(id))throw invalid();
    const ref=threads.doc(id),[appointment,thread]=await Promise.all([tx.get(requests.doc(id)),tx.get(ref)]);
    const r=appointment.data(),t=thread.data();
    if(!r||!p.id(r.patientUid)||!p.id(r.providerUid)||!p.id(r.slotId))throw deny();
    const role=r.patientUid===uid?'patient':r.providerUid===uid?'doctor':null;
    if(!role)throw deny();
    const slot=(await tx.get(slots.doc(r.slotId))).data();
    if(!slot||slot.providerUid!==r.providerUid||!p.id(slot.organizationId))throw deny();
    const org=slot.organizationId;
    if(t&&(t.patientUid!==r.patientUid||t.providerUid!==r.providerUid||t.organizationId!==org))throw deny();
    // Patient retains access to their own prior administrative messages and may revoke consent.
    if(role==='doctor'||(write&&!close)){
      const [member,credential,hospital,provider]=await Promise.all([
        tx.get(db.collection('masterProviderMembersV1').doc(r.providerUid)),
        tx.get(db.collection('plusDoctorCredentialsV1').doc(r.providerUid)),
        tx.get(db.collection('verifiedHospitalsV1').doc(org)),
        tx.get(db.collection('appointmentProvidersV1').doc(r.providerUid))
      ]);
      const g=member.data(),h=hospital.data(),profile=provider.data(),now=Date.now();
      if(g?.active!==true||g.role!=='hospital'||g.duty!=='doctor'||g.organizationId!==org||
        !Number.isSafeInteger(g.accessUntilMs)||g.accessUntilMs<=now||!p.doctorApproved(credential.data(),org,now)||
        h?.active!==true||h.verified!==true||profile?.active!==true||profile.organizationId!==org)throw deny();
      if(role==='doctor'&&(!p.strongSession(req.auth,now)||!p.activeGrant(g,req.auth,now)))throw deny();
      if(r.state!=='confirmed'||!Number.isSafeInteger(r.startMs)||r.startMs+7*86400000<=now)throw deny();
    }
    return {uid,id,role,ref,t,r,org};
  }
  const setAppointmentCommunicationConsentV1=onCall(opts,async req=>{
    const consent=req.data?.consent;
    if(typeof consent!=='boolean')throw invalid();
    return db.runTransaction(async tx=>{
      const c=await context(req,tx,{write:true,close:!consent});
      if(c.role!=='patient')throw deny();
      if(!c.t&&!consent)return {enabled:false};
      if(c.t)tx.update(c.ref,{enabled:consent,updatedAt:FieldValue.serverTimestamp()});
      else tx.create(c.ref,{patientUid:c.r.patientUid,providerUid:c.r.providerUid,organizationId:c.org,enabled:true,count:0,createdAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
      return {enabled:consent};
    });
  });
  const listAppointmentCommunicationV1=onCall(opts,async req=>db.runTransaction(async tx=>{
    const c=await context(req,tx);
    if(c.role==='doctor'&&c.t?.enabled!==true)throw deny();
    const q=await tx.get(c.ref.collection('messages').orderBy('sequence','asc').limit(50));
    const now=Date.now();
    const open=c.r.state==='confirmed'&&Number.isSafeInteger(c.r.startMs)&&c.r.startMs+7*86400000>now;
    return {role:c.role,consentEnabled:c.t?.enabled===true,canEnable:open,enabled:c.t?.enabled===true&&open,messages:q.docs.map(d=>projectMessage(d,now)).filter(Boolean),topics:topics[c.role]};
  }));
  const sendAppointmentCommunicationV1=onCall(opts,async req=>{
    const token=req.data?.token,text=req.data?.text;
    if(!p.id(token)||token.length<20||typeof text!=='string')throw invalid();
    return db.runTransaction(async tx=>{
      const c=await context(req,tx,{write:true});
      if(c.t?.enabled!==true||!topics[c.role].includes(text))throw deny();
      const ref=c.ref.collection('messages').doc(createHash('sha256').update(JSON.stringify([c.uid,token])).digest('hex'));
      const existing=(await tx.get(ref)).data();
      if(existing){if(existing.role!==c.role||existing.text!==text)throw invalid();return {id:ref.id,sequence:existing.sequence};}
      const count=c.t.count;
      if(!Number.isSafeInteger(count)||count<0||count>=50)throw new HttpsError('resource-exhausted','Conversation limit reached; contact clinic.');
      const sequence=count+1;
      tx.create(ref,{role:c.role,text,sequence,createdMs:Date.now(),createdAt:FieldValue.serverTimestamp()});
      tx.update(c.ref,{count:sequence,updatedAt:FieldValue.serverTimestamp()});
      return {id:ref.id,sequence};
    });
  });
  return {setAppointmentCommunicationConsentV1,listAppointmentCommunicationV1,sendAppointmentCommunicationV1};
};
