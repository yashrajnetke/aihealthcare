/** Return only complete, user-visible text from the provider response. */
function readProviderAnswer(response) {
  if (!Array.isArray(response?.candidates)) return null;
  const candidate = response.candidates[0];
  if (response?.promptFeedback?.blockReason || candidate?.finishReason !== 'STOP') {
    return null;
  }
  const parts = candidate.content?.parts;
  if (!Array.isArray(parts)) return null;

  // Reject unsupported actions even when a provider labels a part as internal thought.
  if (parts.some(part => !part || typeof part !== 'object' || Array.isArray(part) ||
      (Object.hasOwn(part, 'thought') && typeof part.thought !== 'boolean') ||
      ['functionCall', 'functionResponse', 'inlineData', 'fileData', 'executableCode', 'codeExecutionResult']
        .some(key => Object.hasOwn(part, key)) ||
      (part.thought !== true && typeof part.text !== 'string'))) return null;
  const answer = parts
    .filter(part => part.thought !== true && typeof part.text === 'string')
    .map(part => part.text)
    .join('')
    .trim();

  return answer.length > 0 && answer.length <= 6000 ? answer : null;
}
module.exports = { readProviderAnswer };
