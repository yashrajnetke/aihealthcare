const {onCall,HttpsError} = require('firebase-functions/v2/https');
const {FieldValue} = require('firebase-admin/firestore');
const p = require('./hospital_bed_policy');
const life = require('./hospital_bed_lifecycle');
const plus = require('./plus_access_policy');

module.exports = function hospitalBedFunctions(db) {
  const options={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
  const hospitals=db.collection('verifiedHospitalsV1');
  const beds=db.collection('hospitalBedSlotsV1');
  const requests=db.collection('hospitalBedRequestsV1');
  const staff=db.collection('hospitalBedStaffV1');
  const quotas=db.collection('internalBedRequestQuotaV1');
  const locks=db.collection('hospitalBedActiveRequestsV1');
  function actor(req) {
    const u=req?.auth?.uid;
    if(!p.uid(u)||req.auth.token?.email_verified!==true) throw new HttpsError('permission-denied','Verified account required.');
    return u;
  }
  async function requireBedStaff(req,who,staffData,tx) {
    if(!plus.strongSession(req.auth))throw new HttpsError('permission-denied','Recent authenticator MFA required.');
    const ref=db.collection('masterProviderMembersV1').doc(who);
    const grant=(await (tx?tx.get(ref):ref.get())).data();
    if(!plus.activeGrant(grant,req.auth)||grant.role!=='hospital'||grant.duty!=='bedManager'||grant.organizationId!==staffData?.hospitalId)
      throw new HttpsError('permission-denied','Approved hospital bed manager required.');
  }
  function summary(id,r) {
    return {id,hospitalId:r.hospitalId,type:r.type,state:life.stateAt(r,Date.now()),hospitalName:r.hospitalName,phone:r.phone,expiresMs:r.expiresMs??null};
  }
  const listHospitalBedOffersV1=onCall(options,async req=>{
    actor(req);
    const area=p.city(req.data?.city);
    const type=req.data?.type;
    if(!area||!p.type(type)) throw new HttpsError('invalid-argument','Choose a city and bed type.');
    const snap=await hospitals.where('cityKey','==',area).limit(30).get();
    const now=Date.now();
    const rows=await Promise.all(snap.docs.filter(d=>p.hospital(d.data(),area)).map(async d=>{
      const available=await beds.where('hospitalId','==',d.id).where('state','==','available').where('type','==',type).limit(20).get();
      const verified=available.docs.filter(b=>p.offer(b.data(),now));
      return {hospitalId:d.id,hospitalName:d.data().name,phone:d.data().phone,type,
        availability:verified.length?'reportedAvailable':'unknown',
        updatedMs:verified.length?Math.min(...verified.map(b=>b.data().updatedMs)):null};
    }));
    return {hospitals:rows};
  });
  const requestHospitalBedV1=onCall(options,async req=>{
    const patient=actor(req);
    const {hospitalId,type,token,consent}=req.data??{};
    if(!p.id(hospitalId)||!p.type(type)||!p.id(token)||token.length<20||consent!==true)
      throw new HttpsError('invalid-argument','Select a hospital and confirm consent.');
    const key=p.requestId(patient,token);
    const record=requests.doc(key);
    const lock=locks.doc(life.lockId(patient,hospitalId,type));
    return db.runTransaction(async tx=>{
      const [old,h,q,l]=await Promise.all([tx.get(record),tx.get(hospitals.doc(hospitalId)),tx.get(quotas.doc(patient)),tx.get(lock)]);
      if(old.exists) {
        const v=old.data();
        if(v.patientUid!==patient||v.hospitalId!==hospitalId||v.type!==type)
          throw new HttpsError('failed-precondition','Request token already used.');
        return summary(key,v);
      }
      const data=h.data();
      if(!p.hospital(data,data?.cityKey)||!p.city(data?.cityKey))
        throw new HttpsError('failed-precondition','Hospital not verified or unavailable.');
      const now=Date.now(), day=new Date(now).toISOString().slice(0,10);
      if(l.exists) {
        const priorId=l.data().requestId;
        if(!p.id(priorId)) throw new HttpsError('failed-precondition','Request state unavailable. Contact the hospital.');
        const prior=(await tx.get(requests.doc(priorId))).data();
        if(!prior||prior.patientUid!==patient||prior.hospitalId!==hospitalId||prior.type!==type)
          throw new HttpsError('failed-precondition','Request state unavailable. Contact the hospital.');
        if(life.isActive(prior,now)) return summary(priorId,prior);
      }
      const previous=q.data()??{}, count=previous.day===day?previous.count:0;
      if(!Number.isSafeInteger(count)||count<0||count>=5)
        throw new HttpsError('resource-exhausted','Request limit reached. Contact hospital directly.');
      const row={patientUid:patient,hospitalId,type,state:'requested',hospitalName:data.name,phone:data.phone,expiresMs:now+life.pendingMs,createdAt:FieldValue.serverTimestamp()};
      tx.create(record,row);
      tx.set(lock,{requestId:key});
      tx.set(quotas.doc(patient),{day,count:count+1});
      return summary(key,row);
    });
  });
  const listHospitalBedRequestsV1=onCall(options,async req=>{
    const patient=actor(req);
    const snap=await requests.where('patientUid','==',patient).limit(50).get();
    return {requests:snap.docs.map(d=>summary(d.id,d.data()))};
  });
  const listAssignedHospitalBedRequestsV1=onCall(options,async req=>{
    const who=actor(req), s=(await staff.doc(who).get()).data();
    if(s?.active!==true||!p.id(s.hospitalId)) throw new HttpsError('permission-denied','Authorized hospital staff only.');
    await requireBedStaff(req,who,s);
    const h=(await hospitals.doc(s.hospitalId).get()).data();
    if(!p.hospital(h,h?.cityKey)) throw new HttpsError('permission-denied','Hospital not verified.');
    const snap=await requests.where('hospitalId','==',s.hospitalId).where('state','in',['requested','hospitalConfirmed','admitted']).limit(50).get();
    return {requests:snap.docs.filter(d=>life.isActive(d.data(),Date.now())).map(d=>summary(d.id,d.data()))};
  });
  const listAssignableHospitalBedsV1=onCall(options,async req=>{
    const who=actor(req), type=req.data?.type;
    if(!p.type(type)) throw new HttpsError('invalid-argument','Select bed type.');
    const member=(await staff.doc(who).get()).data();
    if(member?.active!==true||!p.id(member.hospitalId)) throw new HttpsError('permission-denied','Authorized hospital staff only.');
    await requireBedStaff(req,who,member);
    const h=(await hospitals.doc(member.hospitalId).get()).data();
    if(!p.hospital(h,h?.cityKey)) throw new HttpsError('permission-denied','Hospital not verified.');
    const snap=await beds.where('hospitalId','==',member.hospitalId).where('state','==','available').where('type','==',type).limit(50).get();
    return {beds:snap.docs.filter(d=>p.offer(d.data(),Date.now())).map(d=>({id:d.id,type,updatedMs:d.data().updatedMs}))};
  });
  const confirmHospitalBedV1=onCall(options,async req=>{
    const who=actor(req);
    const {id,bedId,admissionReviewed}=req.data??{};
    if(!p.id(id)||!p.id(bedId)||admissionReviewed!==true)
      throw new HttpsError('invalid-argument','Hospital review and bed selection required.');
    return db.runTransaction(async tx=>{
      const record=requests.doc(id), bed=beds.doc(bedId);
      const [s,r,b]=await Promise.all([tx.get(staff.doc(who)),tx.get(record),tx.get(bed)]);
      const staffData=s.data(), row=r.data(), slot=b.data();
      if(staffData?.active!==true||!p.id(staffData.hospitalId)||row?.hospitalId!==staffData.hospitalId)
        throw new HttpsError('permission-denied','Authorized hospital staff only.');
      await requireBedStaff(req,who,staffData,tx);
      const h=(await tx.get(hospitals.doc(staffData.hospitalId))).data();
      if(!p.hospital(h,h?.cityKey)||life.stateAt(row,Date.now())!=='requested'||!p.offer(slot,Date.now())||slot.hospitalId!==row.hospitalId||slot.type!==row.type)
        throw new HttpsError('failed-precondition','Request or bed no longer available.');
      tx.update(bed,{state:'reserved',requestId:id,updatedMs:Date.now()});
      tx.update(record,{state:'hospitalConfirmed',bedId,confirmedBy:who,confirmedAt:FieldValue.serverTimestamp()});
      return summary(id,{...row,state:'hospitalConfirmed'});
    });
  });
  const updateHospitalBedRequestV1=onCall(options,async req=>{
    const who=actor(req), {id,action,reviewed}=req.data??{};
    if(!p.id(id)||!['cancel','decline','admit','release'].includes(action))
      throw new HttpsError('invalid-argument','Invalid request action.');
    return db.runTransaction(async tx=>{
      const record=requests.doc(id);
      const row=(await tx.get(record)).data();
      if(!row) throw new HttpsError('permission-denied','Request unavailable.');
      const role=action==='cancel'?'patient':'staff';
      if(role==='patient') {
        if(row.patientUid!==who) throw new HttpsError('permission-denied','Request unavailable.');
      } else {
        const member=(await tx.get(staff.doc(who))).data();
        if(member?.active!==true||!p.id(member.hospitalId)||member.hospitalId!==row.hospitalId)
          throw new HttpsError('permission-denied','Authorized hospital staff only.');
        await requireBedStaff(req,who,member,tx);
        const h=(await tx.get(hospitals.doc(member.hospitalId))).data();
        if(!p.hospital(h,h?.cityKey)||reviewed!==true)
          throw new HttpsError('failed-precondition','Hospital review required.');
      }
      const now=Date.now(), next=life.decision(row,action,role,now);
      if(!next) throw new HttpsError('failed-precondition','Action unavailable. Refresh and contact hospital.');
      if(action==='admit'||action==='release') {
        if(!p.id(row.bedId)) throw new HttpsError('failed-precondition','Bed link unavailable.');
        const bed=beds.doc(row.bedId), slot=(await tx.get(bed)).data();
        const expected=row.state==='admitted'?'occupied':'reserved';
        if(!slot||slot.hospitalId!==row.hospitalId||slot.type!==row.type||slot.requestId!==id||slot.state!==expected)
          throw new HttpsError('failed-precondition','Bed inventory changed. Reconcile directly.');
        // Never republish a bed automatically: hospital must verify physical availability.
        tx.update(bed,{state:action==='admit'?'occupied':'needsReview',updatedMs:now});
      }
      tx.update(record,{state:next,updatedAt:FieldValue.serverTimestamp(),lastActorUid:who});
      return summary(id,{...row,state:next});
    });
  });
  return {listHospitalBedOffersV1,requestHospitalBedV1,listHospitalBedRequestsV1,listAssignedHospitalBedRequestsV1,listAssignableHospitalBedsV1,confirmHospitalBedV1,updateHospitalBedRequestV1};
};
