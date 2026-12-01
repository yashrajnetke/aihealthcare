const languages = Object.freeze({en: 'English', mr: 'Marathi', hi: 'Hindi'});

function replyLanguage(code) {
  if (code === undefined) return languages.en;
  return typeof code === 'string' && Object.hasOwn(languages, code) ? languages[code] : null;
}

function quotaCount(record, field, periodField, period) {
  if (record[periodField] !== period) return 0;
  const value = record[field];
  if (!Number.isSafeInteger(value) || value < 0) throw new Error('Invalid stored quota');
  return value;
}

const educationModes = Object.freeze({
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
