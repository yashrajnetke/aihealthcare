function validateQuestion(data) {
  if (!data || typeof data.question !== 'string' || data.consent !== true) return null;
  // Bound raw input before scanning or trimming so padding cannot bypass the limit.
  if (data.question.length > 1500) return null;
  // Reject non-text controls, retaining ordinary tab and line breaks.
  if (/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f]/.test(data.question)) return null;
  const question = data.question.trim();
  return question.length >= 3 && question.length <= 1500 ? question : null;
}
function previousTurn(data){
  if(data?.includePrevious!==true)return [];
  const old=data.previous;
  const question=validateQuestion({question:old?.question,consent:true});
  const answer=old?.answer;
  if(!question||typeof answer!=='string'||answer.length>4000||!answer.trim()||/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f]/.test(answer))return null;
  return [{role:'user',parts:[{text:question}]},{role:'model',parts:[{text:answer}]}];
}
function validModel(model) {
  return typeof model === 'string' && model.length <= 128 &&
    /^gemini-[a-zA-Z0-9][a-zA-Z0-9.-]*(?![\s\S])/.test(model) &&
    /[a-zA-Z0-9]$/.test(model) && !model.includes('..');
}
module.exports = { validateQuestion, validModel, previousTurn };
