// Clinician-authored text records. Not an automated prescribing or diagnostic service.
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {FieldValue}=require('firebase-admin/firestore');
const {createHash}=require('node:crypto');
const p=require('./plus_access_policy');
const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
const deny=()=>new HttpsError('permission-denied','Clinical record unavailable.');
const invalid=()=>new HttpsError('invalid-argument','Invalid clinical record.');
const clean=(v,max)=>typeof v==='string'&&v.trim().length>0&&v.length<=max&&!/[\x00-\x08\x0b-\x1f\x7f]/.test(v)?v.trim():null;
const kinds=['report','prescription'];
function publicClinicalRecord(id,r){
  if(!p.id(id)||!r||!kinds.includes(r.kind)||!clean(r.title,120)||!clean(r.body,8000)||
    !Number.isSafeInteger(r.sequence)||r.sequence<1||r.sequence>50||
    !Number.isSafeInteger(r.createdMs)||r.createdMs<=0||r.createdMs>253402300799999)return null;
  const a=r.author;
  if(!a||!clean(a.name,100)||!clean(a.facility,150)||!clean(a.council,80)||!clean(a.registrationNumber,80))return null;
  return {id,kind:r.kind,title:r.title,body:r.body,
    author:{name:a.name,facility:a.facility,council:a.council,registrationNumber:a.registrationNumber},
    sequence:r.sequence,createdMs:r.createdMs};
}
module.exports=function(db){
  const appointments=db.collection('appointmentRequestsV1'),slots=db.collection('appointmentSlotsV1'),clinical=db.collection('appointmentClinicalRecordsV1'),audit=db.collection('clinicalRecordAuditV1');
  async function scope(req,tx,requireDoctor=false){
    const uid=req?.auth?.uid,id=req.data?.appointmentId;
    if(!p.id(uid)||req.auth.token?.email_verified!==true||!p.id(id))throw deny();
    const ref=clinical.doc(id),[appointment,root]=await Promise.all([tx.get(appointments.doc(id)),tx.get(ref)]);
    const r=appointment.data(),c=root.data();
    if(!r||!p.id(r.patientUid)||!p.id(r.providerUid)||!p.id(r.slotId))throw deny();
    const role=r.patientUid===uid?'patient':r.providerUid===uid?'doctor':null;
    if(!role)throw deny();
    const slot=(await tx.get(slots.doc(r.slotId))).data(),org=slot?.organizationId;
    if(!p.id(org)||slot.providerUid!==r.providerUid)throw deny();
    if(c&&(c.patientUid!==r.patientUid||c.providerUid!==r.providerUid||c.organizationId!==org))throw deny();
    if(role==='doctor'||requireDoctor){
      const now=Date.now(),[member,credential,hospital,provider]=await Promise.all([
        tx.get(db.collection('masterProviderMembersV1').doc(r.providerUid)),
        tx.get(db.collection('plusDoctorCredentialsV1').doc(r.providerUid)),
        tx.get(db.collection('verifiedHospitalsV1').doc(org)),
        tx.get(db.collection('appointmentProvidersV1').doc(r.providerUid))
      ]);
      const g=member.data(),cr=credential.data(),h=hospital.data(),pr=provider.data();
      if(g?.active!==true||g.role!=='hospital'||g.duty!=='doctor'||g.organizationId!==org||!Number.isSafeInteger(g.accessUntilMs)||g.accessUntilMs<=now||
        !p.doctorApproved(cr,org,now)||h?.active!==true||h.verified!==true||pr?.active!==true||pr.organizationId!==org||
        !clean(pr.providerName,100)||!clean(h.name,150)||!clean(cr.council,80)||!clean(cr.registrationNumber,80))throw deny();
      if(role==='doctor'&&(!p.strongSession(req.auth,now)||!p.activeGrant(g,req.auth,now)))throw deny();
      if(r.state!=='confirmed'||!Number.isSafeInteger(r.startMs)||r.startMs+30*86400000<=now)throw deny();
      return {uid,id,role,ref,c,r,org,author:{name:pr.providerName,facility:h.name,council:cr.council,registrationNumber:cr.registrationNumber}};
    }
    return {uid,id,role,ref,c,r,org};
  }
  const setClinicalRecordConsentV1=onCall(opts,async req=>{
    const enabled=req.data?.enabled;
    if(typeof enabled!=='boolean')throw invalid();
    return db.runTransaction(async tx=>{
      const s=await scope(req,tx,enabled);
      if(s.role!=='patient')throw deny();
      if(s.c)tx.update(s.ref,{enabled,updatedAt:FieldValue.serverTimestamp()});
      else if(enabled)tx.create(s.ref,{patientUid:s.r.patientUid,providerUid:s.r.providerUid,organizationId:s.org,enabled:true,count:0,createdAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
      tx.create(audit.doc(),{appointmentId:s.id,actorUid:s.uid,action:enabled?'consentGranted':'consentRevoked',createdAt:FieldValue.serverTimestamp()});
      return {enabled};
    });
  });
  const listClinicalRecordsV1=onCall(opts,async req=>db.runTransaction(async tx=>{
    const s=await scope(req,tx);
    if(s.role==='doctor'&&s.c?.enabled!==true)throw deny();
    const q=await tx.get(s.ref.collection('records').orderBy('sequence','asc').limit(50));
    const records=q.docs.map(d=>publicClinicalRecord(d.id,d.data())).filter(Boolean);
    return {role:s.role,consentEnabled:s.c?.enabled===true,canIssue:s.role==='doctor'&&s.c?.enabled===true,
      records,omittedCount:q.docs.length-records.length};
  }));
  const issueClinicalRecordV1=onCall(opts,async req=>{
    const d=req.data??{},title=clean(d.title,120),body=clean(d.body,8000);
    if(!kinds.includes(d.kind)||!title||!body||d.reviewed!==true||!p.id(d.token)||d.token.length<20)throw invalid();
    return db.runTransaction(async tx=>{
      const s=await scope(req,tx,true);
      if(s.role!=='doctor'||s.c?.enabled!==true)throw deny();
      if(Date.now()<s.r.startMs)throw new HttpsError('failed-precondition','Record only after the scheduled consultation begins.');
      const ref=s.ref.collection('records').doc(createHash('sha256').update(JSON.stringify([s.uid,d.token])).digest('hex')),existing=(await tx.get(ref)).data();
      if(existing){if(existing.kind!==d.kind||existing.title!==title||existing.body!==body)throw invalid();return {id:ref.id,sequence:existing.sequence};}
      const count=s.c.count;
      if(!Number.isSafeInteger(count)||count<0||count>=50)throw new HttpsError('resource-exhausted','Record limit reached.');
      const sequence=count+1;
      tx.create(ref,{kind:d.kind,title,body,author:s.author,sequence,createdMs:Date.now(),createdAt:FieldValue.serverTimestamp()});
      tx.update(s.ref,{count:sequence,updatedAt:FieldValue.serverTimestamp()});
      tx.create(audit.doc(),{appointmentId:s.id,actorUid:s.uid,recordId:ref.id,action:'clinicianRecorded',kind:d.kind,createdAt:FieldValue.serverTimestamp()});
      return {id:ref.id,sequence};
    });
  });
  return {setClinicalRecordConsentV1,listClinicalRecordsV1,issueClinicalRecordV1};
};
