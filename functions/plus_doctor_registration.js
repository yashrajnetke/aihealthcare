const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {FieldValue}=require('firebase-admin/firestore');
const p=require('./plus_access_policy');
module.exports=function doctorRegistration(db){
  const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
  const invites=db.collection('plusDoctorInvitesV1'), credentials=db.collection('plusDoctorCredentialsV1'),
    reviewers=db.collection('plusCredentialReviewersV1'), hospitals=db.collection('verifiedHospitalsV1'),
    licenses=db.collection('plusDoctorLicenseLocksV1'), audit=db.collection('plusCredentialAuditV1');
  const actor=req=>{
    if(!p.strongSession(req?.auth))throw new HttpsError('permission-denied','Verified email and recent authenticator MFA required.');
    return req.auth.uid;
  };
  const validReviewId=value=>p.id(value)&&!/^__.*__$/.test(value);
  const priorReview=(row,subject,reviewer)=>validReviewId(row.hospitalReviewer)&&
    row.hospitalReviewer!==subject&&row.hospitalReviewer!==reviewer&&validReviewId(row.hospitalEvidenceRef);
  const status=row=>({status:row?.status??'notSubmitted',validUntilMs:row?.validUntilMs??null});
  const submitPlusDoctorRegistrationV1=onCall(opts,async req=>{
    const uid=actor(req),input=p.credentialInput(req.data);
    if(!input)throw new HttpsError('invalid-argument','Registration council, number and consent required.');
    return db.runTransaction(async tx=>{
      const ref=credentials.doc(uid),invite=(await tx.get(invites.doc(uid))).data(),old=(await tx.get(ref)).data();
      if(old) return status(old);
      if(invite?.active!==true||!p.id(invite.organizationId)||!Number.isSafeInteger(invite.expiresMs)||invite.expiresMs<=Date.now())
        throw new HttpsError('permission-denied','Valid hospital invitation required.');
      const org=(await tx.get(hospitals.doc(invite.organizationId))).data();
      if(org?.active!==true||org.verified!==true)throw new HttpsError('permission-denied','Verified hospital required.');
      const lock=licenses.doc(input.licenseKey), existing=(await tx.get(lock)).data();
      if(existing)throw new HttpsError('failed-precondition','Registration requires manual review.');
      const row={...input,organizationId:invite.organizationId,status:'pendingHospitalReview',submittedAt:FieldValue.serverTimestamp()};
      tx.create(ref,row);tx.create(lock,{ownerUid:uid});tx.update(invites.doc(uid),{active:false});
      tx.create(audit.doc(),{actorUid:uid,subjectUid:uid,action:'submitted',createdAt:FieldValue.serverTimestamp()});
      return status(row);
    });
  });
  const getPlusDoctorRegistrationStatusV1=onCall(opts,async req=>status((await credentials.doc(actor(req)).get()).data()));
  const reviewPlusDoctorRegistrationV1=onCall(opts,async req=>{
    const uid=actor(req), {subjectUid,decision,evidenceRef,validUntilMs}=req.data??{};
    if(!p.id(subjectUid)||subjectUid===uid||!['approve','reject'].includes(decision)||!p.id(evidenceRef))
      throw new HttpsError('invalid-argument','Independent review and evidence reference required.');
    return db.runTransaction(async tx=>{
      const ref=credentials.doc(subjectUid),r=(await tx.get(ref)).data(),reviewer=(await tx.get(reviewers.doc(uid))).data(), now=Date.now();
      if(!r||!validReviewId(r.organizationId)||reviewer?.active!==true||!Number.isSafeInteger(reviewer.accessUntilMs)||reviewer.accessUntilMs<=now)
        throw new HttpsError('permission-denied','Reviewer unavailable.');
      const org=(await tx.get(hospitals.doc(r.organizationId))).data();
      if(org?.active!==true||org.verified!==true)throw new HttpsError('permission-denied','Hospital unavailable.');
      const first=r.status==='pendingHospitalReview'&&reviewer.role==='hospitalCredentialReviewer'&&reviewer.organizationId===r.organizationId;
      const second=r.status==='pendingPlatformReview'&&reviewer.role==='platformCredentialReviewer'&&priorReview(r,subjectUid,uid);
      if(!first&&!second)throw new HttpsError('permission-denied','Independent reviewer stage required.');
      let patch={status:'rejected'};
      if(decision==='approve'&&first)patch={status:'pendingPlatformReview',hospitalReviewer:uid,hospitalEvidenceRef:evidenceRef};
      if(decision==='approve'&&second){
        if(!Number.isSafeInteger(validUntilMs)||validUntilMs<=now||validUntilMs>now+365*86400000)
          throw new HttpsError('invalid-argument','Set a valid re-verification deadline within one year.');
        patch={status:'approved',platformReviewer:uid,platformEvidenceRef:evidenceRef,validUntilMs};
      }
      tx.update(ref,{...patch,updatedAt:FieldValue.serverTimestamp()});
      tx.create(audit.doc(),{actorUid:uid,subjectUid,action:patch.status,evidenceRef,createdAt:FieldValue.serverTimestamp()});
      return status({...r,...patch});
    });
  });
  const listPlusCredentialReviewQueueV1=onCall(opts,async req=>{
    const uid=actor(req),r=(await reviewers.doc(uid).get()).data(),now=Date.now();
    if(r?.active!==true||!Number.isSafeInteger(r.accessUntilMs)||r.accessUntilMs<=now)
      throw new HttpsError('permission-denied','Active credential reviewer required.');
    let query;
    if(r.role==='hospitalCredentialReviewer'&&p.id(r.organizationId)){
      const h=(await hospitals.doc(r.organizationId).get()).data();
      if(h?.active!==true||h.verified!==true)throw new HttpsError('permission-denied','Verified hospital required.');
      query=credentials.where('organizationId','==',r.organizationId).where('status','==','pendingHospitalReview');
    }else if(r.role==='platformCredentialReviewer'){
      query=credentials.where('status','==','pendingPlatformReview');
    }else throw new HttpsError('permission-denied','Credential reviewer required.');
    const snap=await query.limit(50).get(),rows=[];
    for(const doc of snap.docs){
      const c=doc.data();
      if(!c||!validReviewId(doc.id)||doc.id===uid||!validReviewId(c.organizationId)||c.hospitalReviewer===uid)continue;
      if(r.role==='platformCredentialReviewer'&&!priorReview(c,doc.id,uid))continue;
      const h=(await hospitals.doc(c.organizationId).get()).data();
      if(h?.active!==true||h.verified!==true)continue;
      rows.push({subjectUid:doc.id,organizationId:c.organizationId,council:c.council,registrationNumber:c.registrationNumber,status:c.status});
    }
    return {role:r.role,requests:rows};
  });
  return {submitPlusDoctorRegistrationV1,getPlusDoctorRegistrationStatusV1,reviewPlusDoctorRegistrationV1,listPlusCredentialReviewQueueV1};
};
