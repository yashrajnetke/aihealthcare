const {activeFacility,GROUPS}=require('./blood_coordination_policy');
const {onCall, HttpsError} = require('firebase-functions/v2/https');
const {FieldValue} = require('firebase-admin/firestore');
const {validId, cityKey, validSlot, transition} = require('./appointment_policy');
const {queueAppointmentNotice,appointmentInboxFunctions} = require('./appointment_inbox');

module.exports = function appointmentFunctions(db) {
  const options = {region:'us-central1', maxInstances:2, concurrency:10, timeoutSeconds:30};
  const slots = db.collection('appointmentSlotsV1');
  const providers = db.collection('appointmentProvidersV1');
  const requests = db.collection('appointmentRequestsV1');
  function uid(req) {
    if (!req.auth || req.auth.token.email_verified !== true) {
      throw new HttpsError('permission-denied','Verified account required.');
    }
    return req.auth.uid;
  }
  function providerActive(doc) {
    return doc.exists && doc.data().active === true;
  }
  function publicSlot(id, s) {
    return {id,...(s.kind==='donation'?{kind:'donation'}:{}), providerName:s.providerName, facility:s.facility, city:s.cityKey, startMs:s.startMs};
  }
  function publicRequest(id, s) {
    return {...publicSlot(id,s), state:s.state};
  }
  const listAppointmentSlotsV1 = onCall(options, async req => {
    uid(req);
    const city = cityKey(req.data?.city);
    if (!city) throw new HttpsError('invalid-argument','Enter a city.');
    const now = Date.now();
    const donation=req.data?.kind==='donation';
    let query=slots.where('cityKey','==',city);
    if(donation)query=query.where('kind','==','donation');
    const snapshot=await query.limit(100).get();
    const candidates = snapshot.docs.filter(doc => validSlot(doc.data(),now)&&(doc.get('kind')==='donation')===donation)
      .sort((a,b) => a.data().startMs - b.data().startMs).slice(0,30);
    const active = new Map();
    await Promise.all([...new Set(candidates.map(doc => doc.data().providerUid))].map(async id => {
      active.set(id,providerActive(await providers.doc(id).get()));
    }));
    return {slots:candidates.filter(doc => active.get(doc.data().providerUid))
      .map(doc => publicSlot(doc.id,doc.data()))};
  });
  const requestAppointmentV1 = onCall(options, async req => {
    const patient = uid(req);
    const slotId = req.data?.slotId;
    if (!validId(slotId) || req.data?.consent !== true) {
      throw new HttpsError('invalid-argument','Select a slot and confirm consent.');
    }
    const slotRef = slots.doc(slotId);
    const record = requests.doc();
    const quota = db.collection('internalAppointmentQuotaV1').doc(patient);
    await db.runTransaction(async tx => {
      const now = Date.now();
      const doc = await tx.get(slotRef);
      const s = doc.data();
      if (!doc.exists || !validSlot(s,now) || s.providerUid === patient) {
        throw new HttpsError('failed-precondition','Slot is no longer available.');
      }
      const [provider, counter] = await Promise.all([tx.get(providers.doc(s.providerUid)),tx.get(quota)]);
      if(s.kind==='donation'&&(!validId(s.facilityId)||provider.data()?.donationFacilityId!==s.facilityId||
        !activeFacility((await tx.get(db.collection('hospitalResourceFacilitiesV1').doc(s.facilityId))).data())))
        throw new HttpsError('failed-precondition','Donation facility unavailable.');
      if (!providerActive(provider)) throw new HttpsError('failed-precondition','Provider unavailable.');
      const day = new Date(now).toISOString().slice(0,10);
      const q = counter.data() || {};
      const count = q.day === day ? q.count : 0;
      if (!Number.isSafeInteger(count) || count < 0 || count >= 5) {
        throw new HttpsError('resource-exhausted','Daily request limit reached.');
      }
      tx.create(record,{
        patientUid:patient, providerUid:s.providerUid, slotId,kind:s.kind==='donation'?'donation':'clinic',
        ...(s.kind==='donation'?{facilityId:s.facilityId}:{}),
        providerName:s.providerName, facility:s.facility, cityKey:s.cityKey,
        startMs:s.startMs, state:'requested', createdAt:FieldValue.serverTimestamp(),
        updatedAt:FieldValue.serverTimestamp()
      });
      tx.update(slotRef,{state:'requested', requestId:record.id});
      tx.set(quota,{day,count:count+1});
      queueAppointmentNotice(db,tx,record.id,'requested',patient,s.providerUid);
    });
    return {id:record.id,state:'requested'};
  });
  const listAppointmentsV1 = onCall(options, async req => {
    const actor = uid(req);
    const doctor = req.data?.providerView === true;
    if (doctor && !providerActive(await providers.doc(actor).get())) {
      throw new HttpsError('permission-denied','Authorized provider account required.');
    }
    const snapshot = await requests.where(doctor?'providerUid':'patientUid','==',actor).limit(100).get();
    return {appointments:snapshot.docs.filter(doc=>req.data?.kind!=='donation'||doc.get('kind')==='donation').map(doc => publicRequest(doc.id,doc.data()))
      .sort((a,b) => b.startMs-a.startMs)};
  });
  const updateAppointmentV1 = onCall(options, async req => {
    const actor = uid(req);
    const id = req.data?.id;
    const action = req.data?.action;
    if (!validId(id) || !['cancel','confirm','decline','withdraw'].includes(action)) {
      throw new HttpsError('invalid-argument','Invalid action.');
    }
    const ref = requests.doc(id);
    const state = await db.runTransaction(async tx => {
      const record = await tx.get(ref);
      const s = record.data();
      const next = transition(s,actor,action,Date.now());
      if (!next || !validId(s.slotId)) throw new HttpsError('failed-precondition','Action not available.');
      if (action !== 'cancel' && !providerActive(await tx.get(providers.doc(actor)))) {
        throw new HttpsError('permission-denied','Provider authorization required.');
      }
      const slotRef = slots.doc(s.slotId);
      const slot = await tx.get(slotRef);
      if (!slot.exists || slot.data().requestId !== id || slot.data().providerUid !== s.providerUid ||
          slot.data().state !== s.state) throw new HttpsError('failed-precondition','Slot changed.');
      if(s.kind==='donation'&&action==='confirm'){
        const p=(await tx.get(providers.doc(actor))).data();
        if(p?.donationFacilityId!==s.facilityId||!activeFacility((await tx.get(db.collection('hospitalResourceFacilitiesV1').doc(s.facilityId))).data()))
          throw new HttpsError('permission-denied','Donation facility unavailable.');
      }
      tx.update(ref,{state:next,...(s.kind==='donation'?{reminderMs:next==='confirmed'?Math.max(Date.now(),s.startMs-3600000):null}:{}),updatedAt:FieldValue.serverTimestamp()});
      // A provider withdrawal means the clinic is no longer offering this slot.
      // Do not reopen it for another patient without administrative review.
      tx.update(slotRef,next === 'confirmed' ? {state:next} :
        {state:next === 'providerCanceled' ? 'withdrawn' : 'available', requestId:FieldValue.delete()});
      queueAppointmentNotice(db,tx,id,next,s.patientUid,s.providerUid);
      return next;
    });
    return {state};
  });
  const publishDonationSlotV1=onCall(options,async req=>{
    const owner=uid(req),startMs=req.data?.startMs,now=Date.now();
    if(!Number.isSafeInteger(startMs)||startMs%60000!==0||startMs<=now||startMs>now+90*86400000)
      throw new HttpsError('invalid-argument','Select a future time within 90 days.');
    const slot=slots.doc('donation_'+require('node:crypto').createHash('sha256').update(JSON.stringify([owner,startMs])).digest('hex'));
    return db.runTransaction(async tx=>{
      const p=(await tx.get(providers.doc(owner))).data();
      if(!p?.active||!validId(p.donationFacilityId))throw new HttpsError('permission-denied','Assigned donation provider required.');
      const f=(await tx.get(db.collection('hospitalResourceFacilitiesV1').doc(p.donationFacilityId))).data();
      if(!activeFacility(f))throw new HttpsError('failed-precondition','Facility unavailable.');
      const old=await tx.get(slot);
      if(!old.exists)tx.create(slot,{kind:'donation',providerUid:owner,providerName:'Donation screening',facility:f.name,
        facilityId:p.donationFacilityId,cityKey:f.cityKey,startMs,state:'available'});
      return {id:slot.id,state:old.exists?old.get('state'):'available'};
    });
  });
  const verifyCompletedDonationV1=onCall(options,async req=>{
    const actor=uid(req),{id,group,attest}=req.data||{};
    if(!validId(id)||!GROUPS.includes(group)||attest!==true)
      throw new HttpsError('invalid-argument','Verify the completed donation and blood group.');
    return db.runTransaction(async tx=>{
      const ref=requests.doc(id),r=(await tx.get(ref)).data(),provider=(await tx.get(providers.doc(actor))).data();
      if(!r||r.kind!=='donation'||r.providerUid!==actor||!validId(r.facilityId)||provider?.active!==true||
         provider.donationFacilityId!==r.facilityId)throw new HttpsError('permission-denied','Assigned donation provider required.');
      const f=(await tx.get(db.collection('hospitalResourceFacilitiesV1').doc(r.facilityId))).data();
      if(!activeFacility(f))throw new HttpsError('failed-precondition','Facility unavailable.');
      if(r.state==='completed'&&r.verifiedGroup===group)return {state:'completed'};
      if(r.state!=='confirmed'||r.startMs>Date.now())throw new HttpsError('failed-precondition','Confirmed visit must have started.');
      tx.update(ref,{state:'completed',verifiedGroup:group,reminderMs:null});
      tx.update(slots.doc(r.slotId),{state:'completed'});
      tx.create(db.collection('users').doc(r.patientUid).collection('donations').doc('verified_'+id),{
        source:'hospital-verified',hospital:f.name,bloodGroup:group,donationDate:FieldValue.serverTimestamp(),createdAt:FieldValue.serverTimestamp()});
      return {state:'completed'};
    });
  });
  return {verifyCompletedDonationV1,publishDonationSlotV1,listAppointmentSlotsV1,requestAppointmentV1,listAppointmentsV1,updateAppointmentV1,...appointmentInboxFunctions(db,options)};
};
