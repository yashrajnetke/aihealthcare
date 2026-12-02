const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {MAX_AGE,id,activeFacility,validRequestInput,isOpen,donorMatches,visibleRequest}=require('./blood_coordination_policy');
module.exports=function bloodCoordination(db){
  const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
  const facilities=db.collection('hospitalResourceFacilitiesV1');
  const staff=db.collection('hospitalResourceStaffV1');
  const requests=db.collection('hospitalBloodRequestsV1');
  const donors=db.collection('donorAvailabilityV1');
  const quota=db.collection('internalBloodCoordinationQuotaV1');
  function actor(req){
    if(!id(req.auth?.uid)||req.auth?.token?.email_verified!==true)
      throw new HttpsError('permission-denied','Verified account required.');
    return req.auth.uid;
  }
  function permit(m,f,facilityId){
    if(m?.active!==true||m.facilityId!==facilityId||!activeFacility(f))
      throw new HttpsError('permission-denied','Authorized hospital staff required.');
  }
  async function limit(uid,kind,max){
    const ref=quota.doc(kind+'_'+uid);
    await db.runTransaction(async tx=>{
      const bucket=Math.floor(Date.now()/60000);
      const old=(await tx.get(ref)).data();
      const count=old?.bucket===bucket?old.count:0;
      if(!Number.isSafeInteger(count)||count<0||count>=max)
        throw new HttpsError('resource-exhausted','Try again later.');
      tx.set(ref,{bucket,count:count+1});
    });
  }
  const createHospitalBloodRequestV1=onCall(opts,async req=>{
    const uid=actor(req);
    const {requestId,details,attest}=req.data||{};
    if(!id(requestId)||!validRequestInput(details)||attest!==true)
      throw new HttpsError('invalid-argument','Confirm hospital-approved requirement.');
    await limit(uid,'create',3);
    const ref=requests.doc(requestId);
    return db.runTransaction(async tx=>{
      const [ms,fs,existing]=await Promise.all([tx.get(staff.doc(uid)),tx.get(facilities.doc(details.facilityId)),tx.get(ref)]);
      const f=fs.data();
      permit(ms.data(),f,details.facilityId);
      if(existing.exists){
        const r=existing.data();
        if(r.facilityId!==details.facilityId||r.bloodGroup!==details.bloodGroup||
           r.component!==details.component||r.units!==details.units)
          throw new HttpsError('already-exists','Request identifier already used.');
        return {requestId,state:r.state,expiresAtMs:r.expiresAtMs};
      }
      const day=new Date().toISOString().slice(0,10);
      const daily=quota.doc('facility_'+details.facilityId);
      const q=(await tx.get(daily)).data();
      const n=q?.day===day?q.count:0;
      if(!Number.isSafeInteger(n)||n<0||n>=20)
        throw new HttpsError('resource-exhausted','Daily hospital request limit reached.');
      const now=Date.now();
      tx.create(ref,{...details,cityKey:f.cityKey,state:'open',createdAtMs:now,expiresAtMs:now+MAX_AGE,confirmedUnits:0});
      tx.set(daily,{day,count:n+1});
      return {requestId,state:'open',expiresAtMs:now+MAX_AGE};
    });
  });
  const listEligibleHospitalBloodRequestsV1=onCall(opts,async req=>{
    const uid=actor(req);
    await limit(uid,'list',5);
    const d=(await donors.doc(uid).get()).data();
    if(!d||typeof d.cityKey!=='string'||typeof d.bloodGroup!=='string')
      return {requests:[],truncated:false};
    const now=Date.now();
    const snap=await requests.where('cityKey','==',d.cityKey).where('bloodGroup','==',d.bloodGroup)
      .where('state','==','open').limit(50).get();
    const rows=await Promise.all(snap.docs.map(async doc=>{
      const r=doc.data();
      if(!donorMatches(d,r,now))return null;
      const f=(await facilities.doc(r.facilityId).get()).data();
      const view=visibleRequest(doc.id,r,f,now);
      if(!view)return null;
      const response=(await doc.ref.collection('responses').doc(uid).get()).data();
      return {...view,response:response?.state==='offered'?'offered':'none'};
    }));
    return {requests:rows.filter(Boolean),truncated:snap.size===50};
  });
  const respondHospitalBloodRequestV1=onCall(opts,async req=>{
    const uid=actor(req);
    const {requestId,action,consent}=req.data||{};
    if(!id(requestId)||!['offer','withdraw'].includes(action)||(action==='offer'&&consent!==true))
      throw new HttpsError('invalid-argument','Explicit donor consent required.');
    await limit(uid,'respond',5);
    const ref=requests.doc(requestId);
    const response=ref.collection('responses').doc(uid);
    return db.runTransaction(async tx=>{
      const [rs,ds,previous]=await Promise.all([tx.get(ref),tx.get(donors.doc(uid)),tx.get(response)]);
      if(action==='withdraw'){
        if(previous.data()?.state==='offered')tx.set(response,{state:'withdrawn',updatedAtMs:Date.now()});
        return {state:'withdrawn'};
      }
      const r=rs.data(),now=Date.now();
      if(!donorMatches(ds.data(),r,now))
        throw new HttpsError('failed-precondition','Request is not available for this volunteer.');
      const f=(await tx.get(facilities.doc(r.facilityId))).data();
      if(!visibleRequest(requestId,r,f,now))
        throw new HttpsError('failed-precondition','Hospital request unavailable.');
      tx.set(response,{state:'offered',updatedAtMs:now});
      return {state:'offered'};
    });
  });
  const listAssignedHospitalBloodRequestsV1=onCall(opts,async req=>{
    const uid=actor(req);
    await limit(uid,'staffList',5);
    const m=(await staff.doc(uid).get()).data();
    if(!id(m?.facilityId))throw new HttpsError('permission-denied','Authorized hospital staff required.');
    const f=(await facilities.doc(m.facilityId).get()).data();
    permit(m,f,m.facilityId);
    const snap=await requests.where('facilityId','==',m.facilityId).limit(50).get();
    const now=Date.now();
    const rows=await Promise.all(snap.docs.map(async doc=>{
      const r=doc.data();
      const count=await doc.ref.collection('responses').where('state','==','offered').count().get();
      return {requestId:doc.id,bloodGroup:r.bloodGroup,component:r.component,units:r.units,
        confirmedUnits:r.confirmedUnits,expiresAtMs:r.expiresAtMs,
        state:r.state==='open'&&!isOpen(r,now)?'expired':r.state,offerCount:count.data().count};
    }));
    return {requests:rows,truncated:snap.size===50};
  });
  const updateHospitalBloodRequestV1=onCall(opts,async req=>{
    const uid=actor(req);
    const {requestId,action,confirmedUnits,attest}=req.data||{};
    if(!id(requestId)||!['cancel','record'].includes(action)||attest!==true)
      throw new HttpsError('invalid-argument','Confirm the hospital action.');
    await limit(uid,'update',5);
    const ref=requests.doc(requestId);
    return db.runTransaction(async tx=>{
      const rs=await tx.get(ref),r=rs.data();
      if(!r||!id(r.facilityId))throw new HttpsError('not-found','Request unavailable.');
      const [ms,fs]=await Promise.all([tx.get(staff.doc(uid)),tx.get(facilities.doc(r.facilityId))]);
      permit(ms.data(),fs.data(),r.facilityId);
      if(!isOpen(r,Date.now()))throw new HttpsError('failed-precondition','Request is closed or expired.');
      if(action==='cancel'){
        tx.update(ref,{state:'canceled',updatedAtMs:Date.now()});
        return {state:'canceled'};
      }
      if(!Number.isSafeInteger(confirmedUnits)||confirmedUnits<r.confirmedUnits||confirmedUnits>r.units)
        throw new HttpsError('invalid-argument','Invalid hospital-confirmed unit count.');
      const state=confirmedUnits===r.units?'fulfilled':'open';
      tx.update(ref,{state,confirmedUnits,updatedAtMs:Date.now()});
      return {state,confirmedUnits};
    });
  });
  return {createHospitalBloodRequestV1,listEligibleHospitalBloodRequestsV1,respondHospitalBloodRequestV1,
    listAssignedHospitalBloodRequestsV1,updateHospitalBloodRequestV1};
};
