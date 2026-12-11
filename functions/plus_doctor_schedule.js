// Secure schedule management; uses existing patient appointment slot collection.
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {FieldValue}=require('firebase-admin/firestore');
const {createHash}=require('node:crypto');
const access=require('./plus_access_policy');
const {cityKey,validSlot}=require('./appointment_policy');
const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
const duration=30*60*1000;
const slotKey=(uid,startMs)=>createHash('sha256').update(JSON.stringify([uid,startMs])).digest('hex');
const text=(v,max)=>typeof v==='string'&&v.trim().length>0&&v.length<=max&&!/[\x00-\x1f\x7f]/.test(v);
module.exports=function schedule(db){
  const slots=db.collection('appointmentSlotsV1'),providers=db.collection('appointmentProvidersV1'),members=db.collection('masterProviderMembersV1'),audit=db.collection('masterProviderAuditV1');
  async function doctor(req,tx){
    if(!access.strongSession(req?.auth))throw new HttpsError('permission-denied','Recent authenticator MFA required.');
    const uid=req.auth.uid,get=ref=>tx?tx.get(ref):ref.get();
    const [m,c,p]=await Promise.all([get(members.doc(uid)),get(db.collection('plusDoctorCredentialsV1').doc(uid)),get(providers.doc(uid))]);
    const grant=m.data(),profile=p.data();
    if(!access.activeGrant(grant,req.auth)||grant.duty!=='doctor'||grant.role!=='hospital'||!access.doctorApproved(c.data(),grant.organizationId)||profile?.active!==true||profile.organizationId!==grant.organizationId||!text(profile.providerName,100))
      throw new HttpsError('permission-denied','Approved doctor and verified scheduling profile required.');
    const org=(await get(db.collection('verifiedHospitalsV1').doc(grant.organizationId))).data();
    if(org?.active!==true||org.verified!==true||!text(org.name,150)||!text(org.cityKey,100)||!cityKey(org.cityKey))
      throw new HttpsError('failed-precondition','Verified hospital scheduling details required.');
    return {uid,organizationId:grant.organizationId,providerName:profile.providerName,facility:org.name,cityKey:cityKey(org.cityKey)};
  }
  const listPlusDoctorScheduleV1=onCall(opts,async req=>{
    const d=await doctor(req);
    const s=await slots.where('providerUid','==',d.uid).where('startMs','>=',Date.now()).orderBy('startMs').limit(100).get();
    // A doctor can move hospitals; a UID alone does not authorize old slots.
    const scoped=s.docs.flatMap(doc=>{
      const r=doc.data();
      if(r?.providerUid!==d.uid||r.organizationId!==d.organizationId)return [];
      return [{id:doc.id,providerName:r.providerName,facility:r.facility,city:r.cityKey,startMs:r.startMs,state:r.state}];
    });
    return {slots:scoped};
  });
  const publishPlusDoctorSlotV1=onCall(opts,async req=>{
    const startMs=req.data?.startMs;
    if(!Number.isSafeInteger(startMs)||startMs%duration!==0||req.data?.reviewed!==true)
      throw new HttpsError('invalid-argument','Select a half-hour start and confirm clinic availability.');
    return db.runTransaction(async tx=>{
      const d=await doctor(req,tx),now=Date.now(),row={providerUid:d.uid,organizationId:d.organizationId,providerName:d.providerName,facility:d.facility,cityKey:d.cityKey,startMs,state:'available'};
      if(!validSlot(row,now))throw new HttpsError('invalid-argument','Choose a future time within 90 days.');
      const ref=slots.doc(slotKey(d.uid,startMs)),old=await tx.get(ref);
      if(old.exists){
        const r=old.data();
        if(r.providerUid===d.uid&&r.organizationId===d.organizationId&&r.startMs===startMs&&r.state==='available')return {id:ref.id,state:r.state};
        throw new HttpsError('failed-precondition','Slot already exists; review it instead.');
      }
      const conflicts=await tx.get(slots.where('providerUid','==',d.uid).where('startMs','>',startMs-duration).where('startMs','<',startMs+duration).limit(20));
      if(conflicts.docs.some(doc=>doc.data().state!=='withdrawn'))throw new HttpsError('failed-precondition','Conflicting appointment slot exists.');
      if(conflicts.size>=20)throw new HttpsError('failed-precondition','Schedule needs manual reconciliation.');
      tx.create(ref,{...row,createdAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
      tx.create(audit.doc(),{actorUid:d.uid,organizationId:d.organizationId,action:'publishAppointmentSlot',target:ref.id,createdAt:FieldValue.serverTimestamp()});
      return {id:ref.id,state:'available'};
    });
  });
  const withdrawPlusDoctorSlotV1=onCall(opts,async req=>{
    const id=req.data?.id;
    if(!access.id(id)||req.data?.reviewed!==true)throw new HttpsError('invalid-argument','Confirm withdrawal.');
    return db.runTransaction(async tx=>{
      const d=await doctor(req,tx),ref=slots.doc(id),r=(await tx.get(ref)).data();
      if(r?.providerUid!==d.uid||r.organizationId!==d.organizationId)throw new HttpsError('permission-denied','Slot not managed by this account.');
      if(r.state!=='available'||r.requestId||r.startMs<=Date.now())throw new HttpsError('failed-precondition','Only unbooked future slots may be withdrawn.');
      tx.update(ref,{state:'withdrawn',updatedAt:FieldValue.serverTimestamp()});
      tx.create(audit.doc(),{actorUid:d.uid,organizationId:d.organizationId,action:'withdrawAppointmentSlot',target:id,createdAt:FieldValue.serverTimestamp()});
      return {state:'withdrawn'};
    });
  });
  return {listPlusDoctorScheduleV1,publishPlusDoctorSlotV1,withdrawPlusDoctorSlotV1};
};
