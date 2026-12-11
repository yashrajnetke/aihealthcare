const languages = Object.freeze({en: 'English', mr: 'Marathi', hi: 'Hindi'});

function replyLanguage(code) {
  if (code === undefined) return languages.en;
  return typeof code === 'string' && Object.hasOwn(languages, code) ? languages[code] : null;
}

function validQuotaPeriod(value, periodField) {
  if (periodField === 'minute') return Number.isSafeInteger(value) && value >= 0;
  return periodField === 'day' && typeof value === 'string' &&
    /^\d{4}-\d{2}-\d{2}$/.test(value) && Number.isFinite(Date.parse(value)) &&
    new Date(value).toISOString().slice(0, 10) === value;
}

function quotaCount(record, field, periodField, period) {
  if (!validQuotaPeriod(period, periodField)) throw new Error('Invalid current quota period');
  if (!record || typeof record !== 'object' ||
      ![Object.prototype, null].includes(Object.getPrototypeOf(record))) throw new Error('Invalid quota record');
  const storedPeriod = record[periodField];
  // A delayed transaction must not overwrite a newer quota window.
  if (storedPeriod === undefined) {
    if (Object.keys(record).length !== 0) throw new Error('Invalid stored quota period');
    return 0;
  }
  if (!validQuotaPeriod(storedPeriod, periodField)) throw new Error('Invalid stored quota period');
  if (storedPeriod > period) throw new Error('Invalid stored quota period');
  const value = record[field];
  if (!Number.isSafeInteger(value) || value < 0) throw new Error('Invalid stored quota');
  return storedPeriod === period ? value : 0;
}

const educationModes = Object.freeze({
  app_guide: 'Explain navigation in AI Health Care. Home > Send a blood request > find a facility > review and send. Home > Volunteer invitations manages responses, Book a donation appointment selects a slot, Donation history shows verified badges. Never imply that you took an action or can determine eligibility.',
  general: 'Answer the general health education question.',
  symptoms: 'Explain general possible causes and appropriate professional care; do not rank diagnoses, give a personalized diagnosis, or rule out an emergency.',
  report_terms: 'Explain medical terminology and general meaning of measurements. Do not interpret an individual report as a diagnosis or recommend treatment. Reference intervals vary by laboratory; ask the user to discuss results with a clinician.',
  prevention: 'Give general evidence-based preventive health information, noting individual recommendations may vary.',
  specialty: 'Explain what kinds of healthcare professionals commonly address the concern and when to seek urgent care. Do not assert a diagnosis or recommend a specific provider.',
});
function educationMode(code) {
  if (code === undefined) return educationModes.general;
  return typeof code === 'string' && Object.hasOwn(educationModes, code) ? educationModes[code] : null;
}
module.exports = {replyLanguage, quotaCount, educationMode};
