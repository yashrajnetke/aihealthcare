const GROUPS = ['A+','A-','B+','B-','AB+','AB-','O+','O-'];
const COMPONENTS = ['redCells','platelets','plasma','wholeBlood'];
const MAX_AGE = 24*60*60*1000;
const DONOR_AGE = 7*MAX_AGE;
const id = v => typeof v === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(v);
const text = (v,max) => typeof v === 'string' && v.trim().length > 0 && v.length <= max &&
  !/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(v);
const canonicalCity = v => text(v,100) && v === v.trim().toLowerCase().replace(/\s+/g,' ');
function activeFacility(f) {
  return f?.active === true && text(f.name,150) && canonicalCity(f.cityKey);
}
function validRequestInput(d) {
  return d && typeof d === 'object' && !Array.isArray(d) &&
    Object.keys(d).length === 4 && id(d.facilityId) && GROUPS.includes(d.bloodGroup) &&
    COMPONENTS.includes(d.component) && Number.isSafeInteger(d.units) && d.units >= 1 && d.units <= 20;
}
function isOpen(r,now) {
  return Number.isSafeInteger(now) && now > 0 && r?.state === 'open' && id(r.facilityId) && canonicalCity(r.cityKey) &&
    GROUPS.includes(r.bloodGroup) && COMPONENTS.includes(r.component) &&
    Number.isSafeInteger(r.units) && r.units >= 1 && r.units <= 20 &&
    Number.isSafeInteger(r.confirmedUnits) && r.confirmedUnits >= 0 && r.confirmedUnits < r.units &&
    Number.isSafeInteger(r.createdAtMs) && r.createdAtMs > 0 && Number.isSafeInteger(r.expiresAtMs) &&
    r.createdAtMs <= now && r.expiresAtMs === r.createdAtMs+MAX_AGE && now < r.expiresAtMs;
}
function donorMatches(d,r,now) {
  if (!isOpen(r,now) || d?.cityKey !== r.cityKey || d.bloodGroup !== r.bloodGroup) return false;
  let stamp;
  try {
    if (typeof d?.updatedAt?.toMillis !== 'function') return false;
    stamp = d.updatedAt.toMillis();
  } catch {
    return false;
  }
  return Number.isSafeInteger(stamp) && stamp > 0 && stamp <= now && now-stamp < DONOR_AGE;
}
function visibleRequest(requestId,r,f,now) {
  if (!id(requestId) || !isOpen(r,now) || !activeFacility(f) || f.cityKey !== r.cityKey) return null;
  return {requestId,facilityName:f.name.trim(),city:r.cityKey,bloodGroup:r.bloodGroup,
    component:r.component,units:r.units,confirmedUnits:r.confirmedUnits,expiresAtMs:r.expiresAtMs};
}
module.exports={GROUPS,COMPONENTS,MAX_AGE,id,activeFacility,validRequestInput,isOpen,donorMatches,visibleRequest};
