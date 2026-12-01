/** Return only complete, user-visible text from the provider response. */
function readProviderAnswer(response) {
  if (!Array.isArray(response?.candidates)) return null;
  const candidate = response.candidates[0];
  if (response?.promptFeedback?.blockReason || candidate?.finishReason !== 'STOP') {
    return null;
  }
  const parts = candidate.content?.parts;
  if (!Array.isArray(parts)) return null;

  // Do not present an incomplete tool invocation or non-text response as health advice.
  if (parts.some(part => !part || typeof part !== 'object' ||
      (!part.thought && (typeof part.text !== 'string' ||
        ['functionCall', 'functionResponse', 'inlineData', 'fileData', 'executableCode', 'codeExecutionResult']
          .some(key => Object.hasOwn(part, key)))))) return null;
  const answer = parts
    .filter(part => !part.thought && typeof part.text === 'string')
    .map(part => part.text)
    .join('')
    .trim();

  return answer.length > 0 && answer.length <= 6000 ? answer : null;
}
module.exports = { readProviderAnswer };
