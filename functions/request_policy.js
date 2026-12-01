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

module.exports = {replyLanguage, quotaCount};
