const {validId} = require('./appointment_policy');
const states = new Set(['requested','confirmed','declined','canceled','providerCanceled']);
const roles = new Set(['patient','provider']);

function noticeId(appointmentId, state) {
  if (!validId(appointmentId) || !states.has(state)) return null;
  return appointmentId + '_' + state;
}
function validNoticeId(value) {
  if (typeof value !== 'string') return false;
  const match = /^([A-Za-z0-9_-]{1,128})_(requested|confirmed|declined|canceled|providerCanceled)$/.exec(value);
  return !!match && noticeId(match[1],match[2]) === value;
}
function publicNotice(id, data) {
  if (!data || !validNoticeId(id) || !validId(data.appointmentId) ||
      noticeId(data.appointmentId,data.state) !== id ||
      !roles.has(data.role) || typeof data.read !== 'boolean') return null;
  let createdMs;
  try {
    if (typeof data.createdAt?.toMillis !== 'function') return null;
    createdMs = data.createdAt.toMillis();
  } catch {
    return null;
  }
  if (!Number.isSafeInteger(createdMs) || createdMs <= 0 || createdMs > 253402300799999) return null;
  return {id, appointmentId:data.appointmentId, state:data.state,
    role:data.role, read:data.read, createdMs};
}
module.exports = {noticeId,validNoticeId,publicNotice};
