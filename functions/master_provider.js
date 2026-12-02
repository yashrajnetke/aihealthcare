const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {FieldValue}=require('firebase-admin/firestore');
const p=require('./master_provider_policy');
const access=require('./plus_access_policy');
module.exports=function masterProviderFunctions(db) {
  const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
  const members=db.collection('masterProviderMembersV1'), hospitals=db.collection('verifiedHospitalsV1'),
    banks=db.collection('verifiedBloodBanksV1'), inventory=db.collection('bloodBankReportedStockV1'),
    beds=db.collection('hospitalBedSlotsV1'), audit=db.collection('masterProviderAuditV1');
  function actor(req) {
    const u=req?.auth?.uid;
    if(!access.strongSession(req?.auth)) throw new HttpsError('permission-denied','Verified email and recent authenticator MFA required.');
    return u;
  }
  async function member(uid,req,tx) {
    const get=ref=>tx?tx.get(ref):ref.get();
    const m=(await get(members.doc(uid))).data();
    if(!access.activeGrant(m,req.auth)) throw new HttpsError('permission-denied','Approved staff membership required.');
    const org=(await get((m.role==='hospital'?hospitals:banks).doc(m.organizationId))).data();
    if(org?.active!==true||org.verified!==true) throw new HttpsError('permission-denied','Organization unavailable.');
    if(m.duty==='doctor'&&!access.doctorApproved((await get(db.collection('plusDoctorCredentialsV1').doc(uid))).data(),m.organizationId)) throw new HttpsError('permission-denied','Current independent doctor credential approval required.');
    return m;
  }
  const getMasterProviderAccessV1=onCall(opts,async req=>{
    const m=await member(actor(req),req);
    return {role:m.role,organizationId:m.organizationId,duty:m.duty};
  });
  const listMasterBloodStockV1=onCall(opts,async req=>{
    const m=await member(actor(req),req);
    if(m.role!=='bloodBank') throw new HttpsError('permission-denied','Blood bank staff only.');
    const snap=await inventory.where('organizationId','==',m.organizationId).limit(40).get();
    return {stock:snap.docs.map(d=>{const r=d.data();return {group:r.group,component:r.component,units:r.units,version:r.version,updatedMs:r.updatedMs};})};
  });
  const updateMasterBloodStockV1=onCall(opts,async req=>{
    const uid=actor(req), d=req.data;
    if(!p.validStock(d)) throw new HttpsError('invalid-argument','Invalid stock or missing physical inventory review.');
    return db.runTransaction(async tx=>{
      const m=await member(uid,req,tx);
      if(m.role!=='bloodBank') throw new HttpsError('permission-denied','Blood bank staff only.');
      const ref=inventory.doc(m.organizationId+'_'+d.group.replace('+','pos').replace('-','neg')+'_'+d.component);
      const old=(await tx.get(ref)).data();
      const version=old?.version??0;
      if(version!==d.version||(old&&old.organizationId!==m.organizationId)) throw new HttpsError('failed-precondition','Stock changed; refresh before updating.');
      const row={organizationId:m.organizationId,group:d.group,component:d.component,units:d.units,version:version+1,updatedMs:Date.now()};
      tx.set(ref,row);
      tx.create(audit.doc(),{organizationId:m.organizationId,actorUid:uid,action:'reportedStockUpdate',target:ref.id,previousUnits:old?.units??null,newUnits:d.units,createdAt:FieldValue.serverTimestamp()});
      return {version:row.version};
    });
  });
  const listMasterBedsV1=onCall(opts,async req=>{
    const m=await member(actor(req),req);
    if(m.role!=='hospital'||m.duty!=='bedManager') throw new HttpsError('permission-denied','Hospital staff only.');
    const snap=await beds.where('hospitalId','==',m.organizationId).limit(100).get();
    return {beds:snap.docs.map(d=>{const r=d.data();return {id:d.id,type:r.type,state:r.state,updatedMs:r.updatedMs};})};
  });
  const reviewMasterBedV1=onCall(opts,async req=>{
    const uid=actor(req),d=req.data??{};
    if(!p.id(d.id)||!['available','unavailable'].includes(d.state)||d.reviewed!==true||!Number.isSafeInteger(d.updatedMs))
      throw new HttpsError('invalid-argument','Physical bed review and current revision required.');
    return db.runTransaction(async tx=>{
      const m=await member(uid,req,tx);
      if(m.role!=='hospital'||m.duty!=='bedManager') throw new HttpsError('permission-denied','Hospital staff only.');
      const ref=beds.doc(d.id), old=(await tx.get(ref)).data();
      if(!p.canUpdateBed(old,m.organizationId)||old.updatedMs!==d.updatedMs)
        throw new HttpsError('failed-precondition','Bed changed or requires admission workflow.');
      tx.update(ref,{state:d.state,updatedMs:Math.max(Date.now(),old.updatedMs+1),requestId:FieldValue.delete()});
      tx.create(audit.doc(),{organizationId:m.organizationId,actorUid:uid,action:'physicalBedReview',target:d.id,previousState:old.state,newState:d.state,createdAt:FieldValue.serverTimestamp()});
      return {state:d.state};
    });
  });
  return {getMasterProviderAccessV1,listMasterBloodStockV1,updateMasterBloodStockV1,listMasterBedsV1,reviewMasterBedV1};
};
