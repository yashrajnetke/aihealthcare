const test = require('node:test');
const assert = require('node:assert/strict');
const {validateQuestion, validModel} = require('./validation');
test('requires explicit consent and bounded nonempty questions', () => {
  assert.equal(validateQuestion({question:'  Blood donation basics? ', consent:true}), 'Blood donation basics?');
  for (const input of [null, {}, {question:'hello'}, {question:'  ',consent:true}, {question:'x'.repeat(1501),consent:true}]) assert.equal(validateQuestion(input),null);
});
test('model identifier cannot inject a path or URL', () => {
  assert.equal(validModel('gemini-test-model'),true);
  for (const value of ['https://example.com','gemini-../x','',null]) assert.equal(validModel(value),false);
});
