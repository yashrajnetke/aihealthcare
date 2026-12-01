// Recover an existing active request after a lost response without exposing another patient.
function recoverActiveRequest(slotId, slot, record, patient) {
  if (!slot || !record || !['requested', 'confirmed'].includes(slot.state)) return null;
  if (typeof slot.requestId !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(slot.requestId)) return null;
  if (record.patientUid !== patient || record.slotId !== slotId ||
      record.providerUid !== slot.providerUid || record.startMs !== slot.startMs ||
      record.state !== slot.state) return null;
  return {id: slot.requestId, state: record.state};
}
module.exports = {recoverActiveRequest};
