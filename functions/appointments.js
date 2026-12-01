const {onCall, HttpsError} = require('firebase-functions/v2/https');
const {FieldValue} = require('firebase-admin/firestore');
const {validId, cityKey, validSlot, transition} = require('./appointment_policy');
const {recoverActiveRequest} = require('./appointment_retry');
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
    return {id, providerName:s.providerName, facility:s.facility, city:s.cityKey, startMs:s.startMs};
  }
  function publicRequest(id, s) {
    return {...publicSlot(id,s), state:s.state};
  }
  const listAppointmentSlotsV1 = onCall(options, async req => {
    uid(req);
    const city = cityKey(req.data?.city);
    if (!city) throw new HttpsError('invalid-argument','Enter a city.');
    const now = Date.now();
    const snapshot = await slots.where('cityKey','==',city).limit(100).get();
    const candidates = snapshot.docs.filter(doc => validSlot(doc.data(),now))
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
    return db.runTransaction(async tx => {
      const now = Date.now();
      const doc = await tx.get(slotRef);
      const s = doc.data();
      // Read the existing reservation before charging quota or creating a new request.
      if (doc.exists && ['requested','confirmed'].includes(s.state) && validId(s.requestId)) {
        const existing = await tx.get(requests.doc(s.requestId));
        const recovered = recoverActiveRequest(slotId,s,existing.data(),patient);
        if (recovered) return recovered;
      }
      if (!doc.exists || !validSlot(s,now) || s.providerUid === patient) {
        throw new HttpsError('failed-precondition','Slot is no longer available.');
      }
      const [provider, counter] = await Promise.all([tx.get(providers.doc(s.providerUid)),tx.get(quota)]);
      if (!providerActive(provider)) throw new HttpsError('failed-precondition','Provider unavailable.');
      const day = new Date(now).toISOString().slice(0,10);
      const q = counter.data() || {};
      const count = q.day === day ? q.count : 0;
      if (!Number.isSafeInteger(count) || count < 0 || count >= 5) {
        throw new HttpsError('resource-exhausted','Daily request limit reached.');
      }
      tx.create(record,{
        patientUid:patient, providerUid:s.providerUid, slotId,
        providerName:s.providerName, facility:s.facility, cityKey:s.cityKey,
        startMs:s.startMs, state:'requested', createdAt:FieldValue.serverTimestamp(),
        updatedAt:FieldValue.serverTimestamp()
      });
      tx.update(slotRef,{state:'requested', requestId:record.id});
      tx.set(quota,{day,count:count+1});
      queueAppointmentNotice(db,tx,record.id,'requested',patient,s.providerUid);
      return {id:record.id,state:'requested'};
    });
  });
  const listAppointmentsV1 = onCall(options, async req => {
    const actor = uid(req);
    const doctor = req.data?.providerView === true;
    if (doctor && !providerActive(await providers.doc(actor).get())) {
      throw new HttpsError('permission-denied','Authorized provider account required.');
    }
    const snapshot = await requests.where(doctor?'providerUid':'patientUid','==',actor).limit(100).get();
    return {appointments:snapshot.docs.map(doc => publicRequest(doc.id,doc.data()))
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
      tx.update(ref,{state:next,updatedAt:FieldValue.serverTimestamp()});
      // A provider withdrawal means the clinic is no longer offering this slot.
      // Do not reopen it for another patient without administrative review.
      tx.update(slotRef,next === 'confirmed' ? {state:next} :
        {state:next === 'providerCanceled' ? 'withdrawn' : 'available', requestId:FieldValue.delete()});
      queueAppointmentNotice(db,tx,id,next,s.patientUid,s.providerUid);
      return next;
    });
    return {state};
  });
  return {listAppointmentSlotsV1,requestAppointmentV1,listAppointmentsV1,updateAppointmentV1,...appointmentInboxFunctions(db,options)};
};
