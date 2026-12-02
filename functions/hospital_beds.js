const {onCall,HttpsError} = require('firebase-functions/v2/https');
const {FieldValue} = require('firebase-admin/firestore');
const p = require('./hospital_bed_policy');

module.exports = function hospitalBedFunctions(db) {
  const options={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
  const hospitals=db.collection('verifiedHospitalsV1');
  const beds=db.collection('hospitalBedSlotsV1');
  const requests=db.collection('hospitalBedRequestsV1');
  const staff=db.collection('hospitalBedStaffV1');
  const quotas=db.collection('internalBedRequestQuotaV1');
  function actor(req) {
    const u=req?.auth?.uid;
    if(!p.uid(u)||req.auth.token?.email_verified!==true) throw new HttpsError('permission-denied','Verified account required.');
    return u;
  }
  function summary(id,r) {
    return {id,hospitalId:r.hospitalId,type:r.type,state:r.state,hospitalName:r.hospitalName,phone:r.phone};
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
    return db.runTransaction(async tx=>{
      const [old,h,q]=await Promise.all([tx.get(record),tx.get(hospitals.doc(hospitalId)),tx.get(quotas.doc(patient))]);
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
      const previous=q.data()??{}, count=previous.day===day?previous.count:0;
      if(!Number.isSafeInteger(count)||count<0||count>=5)
        throw new HttpsError('resource-exhausted','Request limit reached. Contact hospital directly.');
      const row={patientUid:patient,hospitalId,type,state:'requested',hospitalName:data.name,phone:data.phone,createdAt:FieldValue.serverTimestamp()};
      tx.create(record,row);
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
    const h=(await hospitals.doc(s.hospitalId).get()).data();
    if(!p.hospital(h,h?.cityKey)) throw new HttpsError('permission-denied','Hospital not verified.');
    const snap=await requests.where('hospitalId','==',s.hospitalId).where('state','==','requested').limit(50).get();
    return {requests:snap.docs.map(d=>summary(d.id,d.data()))};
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
      const h=(await tx.get(hospitals.doc(staffData.hospitalId))).data();
      if(!p.hospital(h,h?.cityKey)||row.state!=='requested'||!p.offer(slot,Date.now())||slot.hospitalId!==row.hospitalId||slot.type!==row.type)
        throw new HttpsError('failed-precondition','Request or bed no longer available.');
      tx.update(bed,{state:'reserved',requestId:id,updatedMs:Date.now()});
      tx.update(record,{state:'hospitalConfirmed',bedId,confirmedBy:who,confirmedAt:FieldValue.serverTimestamp()});
      return summary(id,{...row,state:'hospitalConfirmed'});
    });
  });
  return {listHospitalBedOffersV1,requestHospitalBedV1,listHospitalBedRequestsV1,listAssignedHospitalBedRequestsV1,confirmHospitalBedV1};
};
