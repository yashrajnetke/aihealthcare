const {onCall, HttpsError} = require('firebase-functions/v2/https');
const {validId, cityKey, validFacility, parseCounts, publicReport} = require('./hospital_resource_policy');

module.exports = function hospitalResourceFunctions(db) {
  const options = {region:'us-central1', maxInstances:2, concurrency:10, timeoutSeconds:30};
  const staff = db.collection('hospitalResourceStaffV1');
  const facilities = db.collection('hospitalResourceFacilitiesV1');
  const reports = db.collection('hospitalResourceReportsV1');
  function actor(req) {
    const uid = req.auth?.uid;
    if (!validId(uid) || req.auth.token?.email_verified !== true) {
      throw new HttpsError('permission-denied', 'Verified account required.');
    }
    return uid;
  }
  const publishHospitalResourcesV1 = onCall(options, async req => {
    const uid = actor(req);
    const facilityId = req.data?.facilityId;
    const counts = parseCounts(req.data?.counts);
    if (!validId(facilityId) || !counts || req.data?.attest !== true) {
      throw new HttpsError('invalid-argument', 'Provide facility, current counts and confirmation.');
    }
    const result = await db.runTransaction(async tx => {
      const [membership, facility, previous] = await Promise.all([
        tx.get(staff.doc(uid)), tx.get(facilities.doc(facilityId)), tx.get(reports.doc(facilityId))
      ]);
      const m = membership.data();
      const f = facility.data();
      if (m?.active !== true || m.facilityId !== facilityId || !validFacility(f)) {
        throw new HttpsError('permission-denied', 'Authorized facility staff required.');
      }
      const now = Date.now();
      const last = previous.data()?.reportedAtMs;
      if (last !== undefined && (!Number.isSafeInteger(last) || last > now || now - last < 30000)) {
        throw new HttpsError('resource-exhausted', 'Wait before submitting another report.');
      }
      const report = {facilityId, cityKey:f.cityKey, counts, reportedAtMs:now};
      tx.set(reports.doc(facilityId), report);
      return publicReport(facilityId, f, report, now);
    });
    return {report:result};
  });
  const listHospitalResourcesV1 = onCall(options, async req => {
    actor(req);
    const city = cityKey(req.data?.city);
    if (!city) throw new HttpsError('invalid-argument', 'Enter a city.');
    const snap = await reports.where('cityKey','==',city).limit(50).get();
    const now = Date.now();
    const candidates = await Promise.all(snap.docs.map(async doc => {
      if (!validId(doc.id)) return null;
      const facility = await facilities.doc(doc.id).get();
      const f = facility.data();
      return f?.cityKey === city ? publicReport(doc.id,f,doc.data(),now) : null;
    }));
    return {reports:candidates.filter(Boolean).sort((a,b)=>b.reportedAtMs-a.reportedAtMs),
      checkedAtMs:now, truncated:snap.size === 50,
      notice:'Hospital-reported counts are not reservations. Contact the hospital to confirm.'};
  });
  return {publishHospitalResourcesV1,listHospitalResourcesV1};
};
