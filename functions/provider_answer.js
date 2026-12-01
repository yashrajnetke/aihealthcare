/** Return only complete, user-visible text from the provider response. */
function readProviderAnswer(response) {
  const candidate = response?.candidates?.[0];
  if (response?.promptFeedback?.blockReason || candidate?.finishReason !== 'STOP') {
    return null;
  }
  const parts = candidate.content?.parts;
  if (!Array.isArray(parts)) return null;

  const answer = parts
    .filter(part => part && !part.thought && typeof part.text === 'string')
    .map(part => part.text)
    .join('')
    .trim();

  return answer.length > 0 && answer.length <= 6000 ? answer : null;
}
module.exports = { readProviderAnswer };
