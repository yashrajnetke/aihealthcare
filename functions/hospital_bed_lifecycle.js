const {createHash} = require('node:crypto');
const pendingMs = 15 * 60 * 1000;
const lockId = (patient,hospital,type) => createHash('sha256').update(JSON.stringify([patient,hospital,type])).digest('hex');
function stateAt(row,now) {
  if (!row) return 'unknown';
  if (row.state !== 'requested') return row.state;
  return Number.isSafeInteger(row.expiresMs) && row.expiresMs > now ? 'requested' : 'expired';
}
function isActive(row,now) {
  return ['requested','hospitalConfirmed','admitted'].includes(stateAt(row,now));
}
function decision(row,action,role,now) {
  const state=stateAt(row,now);
  if (role==='patient' && action==='cancel' && state==='requested') return 'canceled';
  if (role==='staff' && action==='decline' && state==='requested') return 'declined';
  if (role==='staff' && action==='admit' && state==='hospitalConfirmed') return 'admitted';
  if (role==='staff' && action==='release' && ['hospitalConfirmed','admitted'].includes(state)) return 'released';
  return null;
}
module.exports={pendingMs,lockId,stateAt,isActive,decision};
