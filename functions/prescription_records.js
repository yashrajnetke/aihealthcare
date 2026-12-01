'use strict';
const {ownerUid, exactKeys, normalizeCreate, normalizeDelete, publicRecord, sameRecord} = require('./prescription_policy');
const MAX_RECORDS = 100;
class RecordError extends Error {
  constructor(code, message) { super(message); this.code = code; }
}
function requireOwner(request) {
  const uid = ownerUid(request);
  if (!uid) throw new RecordError('permission-denied', 'Verified account required.');
  return uid;
}
function createPrescriptionHandlers(store, now = Date.now) {
  return {
    async save(request) {
      const uid = requireOwner(request);
      const at = now();
      const input = normalizeCreate(request.data, at);
      if (!input) throw new RecordError('invalid-argument', 'Invalid record or missing consent.');
      const {requestId, ...fields} = input;
      const result = await store.create(uid, requestId, {...fields, source: 'self-reported', createdAtMs: at});
      const record = publicRecord(requestId, result, now());
      if (!record) throw new RecordError('failed-precondition', 'Record unavailable.');
      return {record};
    },
    async list(request) {
      const uid = requireOwner(request);
      if (request.data !== undefined && !exactKeys(request.data, [])) {
        throw new RecordError('invalid-argument', 'Unexpected request fields.');
      }
      const records = await store.list(uid);
      const at = now();
      if (!Array.isArray(records) || records.length > MAX_RECORDS) {
        throw new RecordError('failed-precondition', 'Record list unavailable.');
      }
      const result = records.map(({id, data}) => publicRecord(id, data, at));
      if (result.some(row => row === null)) throw new RecordError('failed-precondition', 'Record list unavailable.');
      return {records: result};
    },
    async remove(request) {
      const uid = requireOwner(request);
      const id = normalizeDelete(request.data);
      if (!id) throw new RecordError('invalid-argument', 'Confirm record deletion.');
      await store.remove(uid, id);
      return {deleted: true};
    },
  };
}

// All collection paths derive exclusively from verified Firebase auth UID.
// No direct client access should be granted to prescriptionRecordsV1.
function firestorePrescriptionStore(db) {
  const records = uid => db.collection('prescriptionRecordsV1').doc(uid).collection('records');
  return {
    create(uid, id, value) {
      const collection = records(uid);
      const ref = collection.doc(id);
      return db.runTransaction(async tx => {
        const existing = await tx.get(ref);
        if (existing.exists) {
          const old = existing.data();
          if (!sameRecord(old, value)) throw new RecordError('already-exists', 'Record ID already used.');
          return old;
        }
        // A transaction bounds each private account collection. No count supplied by a client.
        const snapshot = await tx.get(collection.limit(MAX_RECORDS));
        if (snapshot.size >= MAX_RECORDS) throw new RecordError('resource-exhausted', 'Record limit reached.');
        tx.create(ref, value);
        return value;
      });
    },
    async list(uid) {
      const snapshot = await records(uid).orderBy('createdAtMs', 'desc').limit(MAX_RECORDS).get();
      return snapshot.docs.map(doc => ({id: doc.id, data: doc.data()}));
    },
    async remove(uid, id) {
      // Firestore delete is idempotent for a missing document.
      await records(uid).doc(id).delete();
    },
  };
}
function prescriptionFunctions(db) {
  const {onCall, HttpsError} = require('firebase-functions/v2/https');
  const handlers = createPrescriptionHandlers(firestorePrescriptionStore(db));
  const wrap = handler => onCall({region:'us-central1', maxInstances:2, concurrency:10, timeoutSeconds:30}, async request => {
    try {
      return await handler(request);
    } catch (error) {
      // Never serialize or log medical text, document contents or provider errors.
      if (error instanceof RecordError) throw new HttpsError(error.code, error.message);
      throw new HttpsError('unavailable', 'Prescription record service unavailable.');
    }
  });
  return {
    savePrescriptionRecordV1: wrap(handlers.save),
    listPrescriptionRecordsV1: wrap(handlers.list),
    deletePrescriptionRecordV1: wrap(handlers.remove),
  };
}
module.exports = {createPrescriptionHandlers, firestorePrescriptionStore, prescriptionFunctions, RecordError, MAX_RECORDS};
