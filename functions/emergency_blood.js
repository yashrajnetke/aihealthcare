'use strict';

const {onCall, HttpsError} = require('firebase-functions/v2/https');
const {onSchedule} = require('firebase-functions/v2/scheduler');
const {onDocumentCreated, onDocumentUpdated} = require('firebase-functions/v2/firestore');
const {getMessaging} = require('firebase-admin/messaging');
const {FieldValue, Timestamp} = require('firebase-admin/firestore');
const {
  normalizeEmergencyRequest, donorsWithinRadius, nextSearchRadius,
  SEARCH_RADII_KM, notificationDedupeKey,
} = require('./emergency_blood_policy');

const REGION = 'asia-south1';
const REQUESTS = 'emergencyBloodRequestsV1';
const DONORS = 'emergencyDonorsV1';
const NOTICES = 'emergencyBloodNotificationsV1';
const RESPONSES = 'emergencyBloodResponsesV1';
const options = {region: REGION, maxInstances: 5, concurrency: 20};
const verifiedUser = request => {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError('permission-denied', 'A verified email account is required.');
  }
  return request.auth.uid;
};
const safeId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const activeState = state => ['searching', 'partiallyFulfilled'].includes(state);
const db = () => require('firebase-admin/firestore').getFirestore();

async function notifyUser(uid, title, body, data = {}) {
  const firestore = db();
  const tokens = await firestore.collection('emergencyDeviceTokensV1').doc(uid).get();
  const values = Array.isArray(tokens.data()?.tokens) ? tokens.data().tokens.filter(t => typeof t === 'string' && t.length < 4096) : [];
  if (!values.length) return;
  const uniqueTokens = [...new Set(values)].slice(0, 20);
  const result = await getMessaging().sendEachForMulticast({
    tokens: uniqueTokens,
    notification: {title, body},
    data: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, String(v)])),
    android: {priority: 'high', notification: {channelId: 'emergency_blood', sound: 'default'}},
  });
  const invalid = [];
  result.responses.forEach((response, index) => {
    if (!response.success && ['messaging/registration-token-not-registered','messaging/invalid-registration-token'].includes(response.error?.code)) {
      invalid.push(uniqueTokens[index]);
    }
  });
  if (invalid.length) await tokens.ref.update({tokens: FieldValue.arrayRemove(...invalid)});
}

async function dispatchRadius(requestId, radiusKm) {
  const firestore = db();
  const requestRef = firestore.collection(REQUESTS).doc(requestId);
  const snapshot = await requestRef.get();
  if (!snapshot.exists) return {sent: 0, state: 'missing'};
  const request = snapshot.data();
  if (!activeState(request.state) || request.expiresAt?.toMillis() <= Date.now()) return {sent: 0, state: request.state};
  const donorsSnapshot = await firestore.collection(DONORS)
    .where('bloodGroup', '==', request.bloodGroup)
    .where('available', '==', true).limit(500).get();
  const donors = donorsSnapshot.docs.map(doc => ({uid: doc.id, ...doc.data()}));
  const already = Array.isArray(request.notifiedDonorUids) ? request.notifiedDonorUids : [];
  const matches = donorsWithinRadius({...request, requesterUid: request.requesterUid}, donors, radiusKm, already);
  let sent = 0;
  for (const donor of matches) {
    const noticeId = notificationDedupeKey(requestId, donor.uid);
    if (!noticeId) continue;
    const noticeRef = firestore.collection(NOTICES).doc(noticeId);
    const created = await firestore.runTransaction(async tx => {
      const [fresh, existing] = await Promise.all([tx.get(requestRef), tx.get(noticeRef)]);
      if (!fresh.exists || !activeState(fresh.data().state) || existing.exists) return false;
      tx.create(noticeRef, {
        requestId, donorUid: donor.uid, requesterUid: request.requesterUid,
        radiusKm, status: 'sent', createdAt: FieldValue.serverTimestamp(),
      });
      tx.update(requestRef, {notifiedDonorUids: FieldValue.arrayUnion(donor.uid), updatedAt: FieldValue.serverTimestamp()});
      return true;
    });
    if (!created) continue;
    sent++;
    try {
      await notifyUser(donor.uid, 'Emergency blood request',
        request.urgency === 'critical' ? 'Critical blood request nearby. Open to review and respond.' : 'A blood request matching your group is nearby.',
        {type: 'emergency_blood', action: 'view_request', requestId});
    } catch (_) {
      await noticeRef.update({status: 'deliveryFailed', updatedAt: FieldValue.serverTimestamp()});
    }
  }
  await requestRef.update({
    currentRadiusKm: radiusKm, lastRadiusAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {sent, state: 'dispatched'};
}

exports.registerEmergencyDonorV1 = onCall(options, async request => {
  const uid = verifiedUser(request);
  const d = request.data || {};
  const group = d.bloodGroup;
  const available = d.available === true;
  if (!['A+','A-','B+','B-','AB+','AB-','O+','O-'].includes(group) ||
      typeof d.consent !== 'boolean' || d.consent !== true ||
      typeof d.latitude !== 'number' || !Number.isFinite(d.latitude) || d.latitude < -90 || d.latitude > 90 ||
      typeof d.longitude !== 'number' || !Number.isFinite(d.longitude) || d.longitude < -180 || d.longitude > 180) {
    throw new HttpsError('invalid-argument', 'Valid blood group, location and explicit consent are required.');
  }
  const ref = db().collection(DONORS).doc(uid);
  await ref.set({
    bloodGroup: group, latitude: d.latitude, longitude: d.longitude,
    available, consent: true, verified: false,
    updatedAt: FieldValue.serverTimestamp(),
  }, {merge: true});
  return {saved: true, eligibility: 'pending_hospital_verification'};
});

exports.registerEmergencyDeviceTokenV1 = onCall(options, async request => {
  const uid = verifiedUser(request);
  const token = request.data?.token;
  if (typeof token !== 'string' || token.length < 20 || token.length > 4096) {
    throw new HttpsError('invalid-argument', 'A valid FCM registration token is required.');
  }
  await db().collection('emergencyDeviceTokensV1').doc(uid).set({
    tokens: FieldValue.arrayUnion(token), updatedAt: FieldValue.serverTimestamp(),
  }, {merge: true});
  return {registered: true};
});

exports.createEmergencyBloodRequestV1 = onCall(options, async request => {
  const uid = verifiedUser(request);
  const normalized = normalizeEmergencyRequest(request.data);
  if (!normalized || request.data?.consent !== true) {
    throw new HttpsError('invalid-argument', 'Complete all valid request fields and confirm sharing consent.');
  }
  const firestore = db();
  const ref = firestore.collection(REQUESTS).doc();
  const now = Timestamp.now();
  await ref.create({
    ...normalized, requesterUid: uid, state: 'searching', currentRadiusKm: 5,
    notifiedDonorUids: [], fulfilledUnits: 0, createdAt: now,
    updatedAt: now, lastRadiusAt: now,
    expiresAt: Timestamp.fromMillis(now.toMillis() + 6 * 60 * 60 * 1000),
    cancelledAt: null, fulfilledAt: null,
  });
  await dispatchRadius(ref.id, 5);
  return {requestId: ref.id, state: 'searching', radiusKm: 5};
});

exports.respondEmergencyBloodRequestV1 = onCall(options, async request => {
  const uid = verifiedUser(request);
  const id = request.data?.requestId;
  const action = request.data?.action;
  if (!safeId(id) || !['accept','unavailable'].includes(action)) {
    throw new HttpsError('invalid-argument', 'Invalid request response.');
  }
  const firestore = db();
  const requestRef = firestore.collection(REQUESTS).doc(id);
  const donorRef = firestore.collection(DONORS).doc(uid);
  const responseRef = firestore.collection(RESPONSES).doc(id + '__' + uid);
  const outcome = await firestore.runTransaction(async tx => {
    const [r, d, prior] = await Promise.all([tx.get(requestRef), tx.get(donorRef), tx.get(responseRef)]);
    if (!r.exists || !d.exists || d.data().verified !== true || d.data().available !== true) {
      throw new HttpsError('failed-precondition', 'Verified available donor and active request required.');
    }
    const record = r.data();
    if (!activeState(record.state) || record.expiresAt?.toMillis() <= Date.now() ||
        d.data().bloodGroup !== record.bloodGroup) {
      throw new HttpsError('failed-precondition', 'Request is no longer available or blood group does not match.');
    }
    if (prior.exists) return {state: prior.data().action, duplicate: true, requesterUid: record.requesterUid};
    tx.create(responseRef, {requestId: id, donorUid: uid, action,
      createdAt: FieldValue.serverTimestamp()});
    if (action === 'accept') {
      tx.update(requestRef, {state: 'partiallyFulfilled', acceptedDonorUids: FieldValue.arrayUnion(uid),
        updatedAt: FieldValue.serverTimestamp()});
    }
    return {state: action, duplicate: false, requesterUid: record.requesterUid};
  });
  if (outcome.state === 'accept' && !outcome.duplicate) {
    await notifyUser(outcome.requesterUid, 'A donor responded',
      'A verified donor has accepted your request. Coordinate with your hospital to confirm eligibility and donation.',
      {type: 'emergency_blood', action: 'view_request', requestId: id});
  }
  return {status: outcome.state, duplicate: outcome.duplicate};
});

exports.updateEmergencyBloodRequestStatusV1 = onCall(options, async request => {
  const uid = verifiedUser(request);
  const id = request.data?.requestId;
  const action = request.data?.action;
  if (!safeId(id) || !['cancel','fulfilled'].includes(action)) throw new HttpsError('invalid-argument','Invalid request action.');
  const ref = db().collection(REQUESTS).doc(id);
  await db().runTransaction(async tx => {
    const snap = await tx.get(ref);
    if (!snap.exists || snap.data().requesterUid !== uid || !activeState(snap.data().state)) {
      throw new HttpsError('permission-denied','Only the requester can close an active request.');
    }
    tx.update(ref, action === 'cancel'
      ? {state:'cancelled',cancelledAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()}
      : {state:'fulfilled',fulfilledAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
  });
  return {state: action === 'cancel' ? 'cancelled' : 'fulfilled'};
});

exports.expandEmergencyBloodSearchV1 = onSchedule({schedule:'every 1 minutes', ...options}, async () => {
  const firestore = db();
  const active = await firestore.collection(REQUESTS).where('state','in',['searching','partiallyFulfilled']).limit(100).get();
  for (const doc of active.docs) {
    const record = doc.data();
    if (record.expiresAt?.toMillis() <= Date.now()) {
      await doc.ref.update({state:'expired',updatedAt:FieldValue.serverTimestamp()});
      continue;
    }
    const last = record.lastRadiusAt?.toMillis() || record.createdAt?.toMillis() || 0;
    if (Date.now() - last < 2 * 60 * 1000) continue;
    const next = nextSearchRadius(record.currentRadiusKm || SEARCH_RADII_KM[0]);
    if (next !== null) await dispatchRadius(doc.id, next);
  }
});

exports.emergencyBloodRequestUpdatedV1 = onDocumentUpdated(
  {document: REQUESTS + '/{requestId}', ...options}, async event => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after || before.state === after.state ||
        !['cancelled','fulfilled','expired'].includes(after.state)) return;
    const firestore = db();
    const notices = await firestore.collection(NOTICES).where('requestId','==',event.params.requestId).limit(500).get();
    const batch = firestore.batch();
    for (const notice of notices.docs) batch.update(notice.ref,{status:'stopped',updatedAt:FieldValue.serverTimestamp()});
    await batch.commit();
  });

exports.emergencyBloodRequestCreatedV1 = onDocumentCreated(
  {document: REQUESTS + '/{requestId}', ...options}, async event => {
    if (event.data?.data()?.state === 'searching') await dispatchRadius(event.params.requestId, 5);
  });
