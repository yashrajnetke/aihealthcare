const MAX_AGE_MS = 30 * 60 * 1000;
const validId = v => typeof v === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(v);
const clean = (v, max) => typeof v === 'string' && v.trim().length > 0 &&
  v.length <= max && !/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(v) ? v.trim() : null;
function cityKey(v) {
  const s = clean(v, 100);
  return s ? s.toLowerCase().replace(/\s+/g, ' ') : null;
}
function validFacility(d) {
  return !!d && d.active === true && clean(d.name, 150) !== null &&
    typeof d.cityKey === 'string' && cityKey(d.cityKey) === d.cityKey;
}
function parseCounts(d) {
  if (!d || typeof d !== 'object' || Array.isArray(d)) return null;
  const keys = ['generalBeds', 'icuBeds', 'ventilators'];
  if (Object.keys(d).length !== keys.length || !keys.every(k => Object.hasOwn(d, k))) return null;
  if (!keys.every(k => Number.isSafeInteger(d[k]) && d[k] >= 0 && d[k] <= 10000)) return null;
  return Object.fromEntries(keys.map(k => [k, d[k]]));
}
function publicReport(id, facility, report, now) {
  if (!validId(id) || !validFacility(facility) || !report || !Number.isSafeInteger(now) || now <= 0 ||
      !Number.isSafeInteger(report.reportedAtMs) || report.reportedAtMs <= 0 ||
      report.reportedAtMs > Number.MAX_SAFE_INTEGER - MAX_AGE_MS || report.reportedAtMs > now ||
      now - report.reportedAtMs >= MAX_AGE_MS) return null;
  const counts = parseCounts(report.counts);
  if (!counts) return null;
  return {facilityId: id, name: facility.name.trim(), city: facility.cityKey,
    ...counts, reportedAtMs: report.reportedAtMs, expiresAtMs: report.reportedAtMs + MAX_AGE_MS};
}
module.exports = {MAX_AGE_MS, validId, cityKey, validFacility, parseCounts, publicReport};
