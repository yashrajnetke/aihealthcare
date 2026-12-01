const {onCall,HttpsError} = require('firebase-functions/v2/https');
const {FieldValue} = require('firebase-admin/firestore');
const {validId} = require('./appointment_policy');
const {noticeId,validNoticeId,publicNotice} = require('./appointment_notice_policy');
function entries(db,uid) {return db.collection('appointmentInboxV1').doc(uid).collection('events');}
function actor(req) {
  const uid = req?.auth?.uid;
  if (!validId(uid) || req?.auth?.token?.email_verified !== true)
    throw new HttpsError('permission-denied','Verified account required.');
  return uid;
}
function queueAppointmentNotice(db,tx,appointmentId,state,patientUid,providerUid) {
  const id = noticeId(appointmentId,state);
  if (!id || !validId(patientUid) || !validId(providerUid) || patientUid === providerUid)
    throw new HttpsError('failed-precondition','Invalid appointment participants.');
  for (const [uid,role] of [[patientUid,'patient'],[providerUid,'provider']]) {
    tx.create(entries(db,uid).doc(id), {
      appointmentId,state,role,read:false,createdAt:FieldValue.serverTimestamp()
    });
  }
}
function appointmentInboxFunctions(db,options) {
  const listAppointmentInboxV1 = onCall(options,async req => {
    const uid = actor(req);
    const snapshot = await entries(db,uid).orderBy('createdAt','desc').limit(50).get();
    return {events:snapshot.docs.map(doc=>publicNotice(doc.id,doc.data())).filter(Boolean)};
  });
  const markAppointmentNoticeReadV1 = onCall(options,async req => {
    const uid = actor(req);
    const id = req.data?.id;
    if (!validNoticeId(id)) throw new HttpsError('invalid-argument','Invalid notification.');
    const ref = entries(db,uid).doc(id);
    await db.runTransaction(async tx => {
      const doc = await tx.get(ref);
      if (!doc.exists || !publicNotice(doc.id,doc.data()))
        throw new HttpsError('not-found','Notification unavailable.');
      if (!doc.data().read) tx.update(ref,{read:true});
    });
    return {read:true};
  });
  return {listAppointmentInboxV1,markAppointmentNoticeReadV1};
}
module.exports = {queueAppointmentNotice,appointmentInboxFunctions};
