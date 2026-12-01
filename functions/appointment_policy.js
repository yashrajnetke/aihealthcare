const validId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
function cityKey(value) {
  if (typeof value !== 'string') return null;
  const normalized = value.trim().toLowerCase().replace(/\s+/g, ' ');
  return normalized.length >= 1 && normalized.length <= 100 ? normalized : null;
}
function validText(value, max) {
  return typeof value === 'string' && value.trim().length > 0 && value.length <= max;
}
function validSlot(slot, now) {
  return !!slot && validId(slot.providerUid) && validText(slot.providerName, 100) &&
    validText(slot.facility, 150) && validText(slot.cityKey, 100) &&
    Number.isSafeInteger(slot.startMs) && slot.startMs > now &&
    slot.startMs <= now + 90 * 86400000 && slot.state === 'available';
}
function transition(record, actor, action, now) {
  if (!record || !Number.isSafeInteger(record.startMs) || record.startMs <= now) return null;
  if (action === 'cancel' && actor === record.patientUid &&
      ['requested', 'confirmed'].includes(record.state)) return 'canceled';
  if (action === 'withdraw' && actor === record.providerUid &&
      record.state === 'confirmed') return 'providerCanceled';
  if (actor === record.providerUid && record.state === 'requested') {
    if (action === 'confirm') return 'confirmed';
    if (action === 'decline') return 'declined';
  }
  return null;
}
module.exports = {validId, cityKey, validSlot, transition};
