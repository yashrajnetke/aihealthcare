const test = require('node:test');
const assert = require('node:assert/strict');
const {noticeId,validNoticeId,publicNotice} = require('./appointment_notice_policy');
test('event IDs reject arbitrary paths and invalid states',()=>{
  assert.equal(noticeId('abc123','confirmed'),'abc123_confirmed');
  assert.equal(noticeId('../abc','confirmed'),null);
  assert.equal(noticeId('abc','sent'),null);
  assert.equal(validNoticeId('abc123_confirmed'),true);
  assert.equal(validNoticeId('abc/def_confirmed'),false);
});
test('public event projection never exposes other participant identifiers',()=>{
  const data={appointmentId:'abc',state:'requested',role:'provider',read:false,
    createdAt:{toMillis:()=>1234},patientUid:'private',providerUid:'private',email:'private'};
  assert.deepEqual(publicNotice('abc_requested',data),
    {id:'abc_requested',appointmentId:'abc',state:'requested',role:'provider',read:false,createdMs:1234});
  assert.equal(publicNotice('abc_confirmed',data),null);
  assert.equal(publicNotice('abc_requested',{...data,role:'admin'}),null);
  assert.equal(publicNotice('abc_requested',{...data,createdAt:null}),null);
});

test('provider cancellation creates a distinct valid event',()=>{
  assert.equal(noticeId('abc','providerCanceled'),'abc_providerCanceled');
  assert.equal(validNoticeId('abc_providerCanceled'),true);
});

test('malformed stored timestamps are discarded without failing other inbox entries',()=>{
  const data={appointmentId:'abc',state:'requested',role:'patient',read:false};
  for (const createdAt of [undefined,null,1234,{}, {toMillis:1234},
    {toMillis:()=>{throw new Error('bad timestamp');}},
    {toMillis:()=>NaN},{toMillis:()=>Infinity},{toMillis:()=>0},
    {toMillis:()=>-1},{toMillis:()=>1.5},{toMillis:()=>Number.MAX_SAFE_INTEGER+1}]) {
    assert.equal(publicNotice('abc_requested',{...data,createdAt}),null);
  }
  const records=[{...data,createdAt:{toMillis:'bad'}},
    {...data,createdAt:{toMillis:()=>1234}}];
  assert.deepEqual(records.map(record=>publicNotice('abc_requested',record)).filter(Boolean),
    [{id:'abc_requested',appointmentId:'abc',state:'requested',role:'patient',read:false,createdMs:1234}]);
});

test('notice timestamps stay inside the Firestore millisecond range',()=>{
  const data={appointmentId:'abc',state:'requested',role:'patient',read:false};
  const maximum=253402300799999;
  assert.equal(publicNotice('abc_requested',{...data,createdAt:{toMillis:()=>maximum}}).createdMs,maximum);
  for (const value of [maximum+1,8640000000000001,Number.MAX_SAFE_INTEGER]) {
    assert.equal(publicNotice('abc_requested',{...data,createdAt:{toMillis:()=>value}}),null);
  }
});
