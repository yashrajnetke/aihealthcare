function validateQuestion(data) {
  if (!data || typeof data.question !== 'string' || data.consent !== true) return null;
  const question = data.question.trim();
  return question.length >= 3 && question.length <= 1500 ? question : null;
}
function validModel(model) {
  return typeof model === 'string' && /^gemini-[a-zA-Z0-9.-]+$/.test(model);
}
module.exports = { validateQuestion, validModel };
