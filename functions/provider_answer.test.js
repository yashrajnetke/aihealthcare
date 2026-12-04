const test = require('node:test');
const assert = require('node:assert/strict');
const { readProviderAnswer } = require('./provider_answer');

function response(finishReason, parts) {
  return { candidates: [{ finishReason, content: { parts } }] };
}

test('returns complete visible text in provider order', () => {
  const parts = [
    { text: 'internal', thought: true },
    { text: ' First ' }, { text: 'sentence. ' },
  ];
  assert.equal(readProviderAnswer(response('STOP', parts)), 'First sentence.');
});

test('does not expose unfinished or blocked responses even if there is text', () => {
  for (const reason of ['MAX_TOKENS', 'SAFETY', 'RECITATION', 'OTHER', undefined]) {
    assert.equal(readProviderAnswer(response(reason, [{ text: 'Incomplete' }])), null);
  }
  const blocked = response('STOP', [{ text: 'Blocked' }]);
  blocked.promptFeedback = { blockReason: 'SAFETY' };
  assert.equal(readProviderAnswer(blocked), null);
});

test('rejects empty, malformed and overlong answers without truncating them', () => {
  for (const input of [null, {}, response('STOP', {}),
    response('STOP', [null, { text: ' ' }]), response('STOP', [{ text: 'a'.repeat(6001) }])]) {
    assert.equal(readProviderAnswer(input), null);
  }
});

test('rejects mixed visible text and unsupported provider actions', () => {
  for (const part of [null, {functionCall: {name:'unknown'}}, {inlineData:{}}, {text:'partial',functionCall:{}}]) {
    assert.equal(readProviderAnswer(response('STOP', [{text:'Unfinished advice'}, part])), null);
  }
  assert.equal(readProviderAnswer({candidates:{0:{finishReason:'STOP',content:{parts:[{text:'text'}]}}}}), null);
});

test('rejects unsupported actions hidden by a thought flag and malformed flag types', () => {
  for (const key of ['functionCall', 'functionResponse', 'inlineData', 'fileData', 'executableCode', 'codeExecutionResult']) {
    assert.equal(readProviderAnswer(response('STOP', [{text:'Partial advice'}, {thought:true,[key]:{}}])), null);
  }
  for (const thought of [null, 'false', 'true', 0, 1, {}, []]) {
    assert.equal(readProviderAnswer(response('STOP', [{text:'Partial advice'}, {thought,text:'hidden'}])), null);
  }
  assert.equal(readProviderAnswer(response('STOP', [{text:'visible',thought:false}, {text:'hidden',thought:true}])), 'visible');
  assert.equal(readProviderAnswer(response('STOP', [{text:'visible'}, []])), null);
});
