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
test('rejects embedded or surrounding non-text controls without changing multilingual text', () => {
  for (const code of [0, 1, 8, 11, 12, 14, 27, 31, 127, 133, 159]) {
    const control = String.fromCharCode(code);
    for (const question of [`${control}hello`, `hello${control}world`, `hello${control}`]) {
      assert.equal(validateQuestion({question,consent:true}),null);
    }
  }
  for (const question of ['रक्तदान म्हणजे काय?', 'रक्तदान क्या है?', 'First line\nSecond line', 'First line\r\nSecond line', 'Hello\tworld']) {
    assert.equal(validateQuestion({question,consent:true}),question);
  }
});
test('rejects malformed or oversized model identifiers including trailing line breaks', () => {
  for (const value of ['gemini-test\n','gemini-test\r','gemini-test\u2028','gemini-test\u2029','gemini-.','gemini-..','gemini--test','gemini-test.','gemini-test-','gemini-2..5-flash','gemini-'+'a'.repeat(122)]) {
    assert.equal(validModel(value),false,value);
  }
  for (const value of ['gemini-2.5-flash','gemini-2.5-pro','gemini-flash-latest','gemini-2.5-flash-preview-09-2025']) assert.equal(validModel(value),true);
});
test('follow-up context needs explicit consent and accepts a single bounded exchange',()=>{
 const {previousTurn}=require('./validation'),previous={question:'Where is history?',answer:'Open Donation history.'};
 assert.deepEqual(previousTurn({previous}),[]);assert.equal(previousTurn({includePrevious:true,previous:{...previous,answer:'x'.repeat(4001)}}),null);
 assert.deepEqual(previousTurn({includePrevious:true,previous}).map(v=>v.role),['user','model']);
});

test('raw question limit cannot be bypassed by padding', () => {
  const bounded = ' '.repeat(1497) + 'abc';
  assert.equal(validateQuestion({question:bounded,consent:true}),'abc');
  for (const question of [bounded+' ', 'abc'+'\n'.repeat(1498), ' '.repeat(100000)+'abc']) {
    assert.equal(validateQuestion({question,consent:true}),null);
  }
});
test('follow-up enforces raw question and answer bounds without altering permitted text', () => {
  const {previousTurn}=require('./validation');
  const previous={question:'रक्तदान म्हणजे काय?',answer:'a'.repeat(4000)};
  assert.deepEqual(previousTurn({includePrevious:true,previous}),[
    {role:'user',parts:[{text:previous.question}]},
    {role:'model',parts:[{text:previous.answer}]},
  ]);
  assert.equal(previousTurn({includePrevious:true,previous:{...previous,question:' '.repeat(1500)+'abc'}}),null);
  assert.equal(previousTurn({includePrevious:true,previous:{...previous,answer:' '.repeat(4000)+'a'}}),null);
  assert.deepEqual(previousTurn({includePrevious:false,previous}),[]);
});
