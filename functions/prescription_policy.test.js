'use strict';
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {normalizeCreate, normalizeDelete, ownerUid, publicRecord, sameRecord} = require('./prescription_policy');
const now = Date.parse('2026-12-01T12:00:00Z');
const id = 'test_record_1234567890';
const sample = {requestId:id, title:' Existing prescription ', instructions:'As written on the original document', prescribedOn:'2026-11-30', consent:true};
test('accepts bounded consented transcription, never adds a medication instruction',()=>{
  assert.deepEqual(normalizeCreate(sample,now), {requestId:id,title:'Existing prescription',instructions:sample.instructions,prescribedOn:sample.prescribedOn});
  assert.equal(normalizeCreate({...sample,instructions:''},now).instructions,'');
});
test('rejects forged owner, missing consent, bad ID, invalid dates, and oversized or control text',()=>{
  for(const change of [{uid:'another-user'},{consent:false},{requestId:'../other'},{prescribedOn:'2026-02-30'},{prescribedOn:'2027-01-01'},{title:' '},{title:'x'.repeat(121)},{instructions:'x'.repeat(501)},{instructions:'x\u0000y'}]) {
    assert.equal(normalizeCreate({...sample,...change},now),null);
  }
  assert.equal(normalizeCreate(null,now),null);
});
test('requires verified auth UID and confirmed owner-scoped deletion',()=>{
  assert.equal(ownerUid({auth:{uid:'account-1',token:{email_verified:true}}}),'account-1');
  assert.equal(ownerUid({auth:{uid:'account-1',token:{email_verified:false}}}),null);
  assert.equal(ownerUid({auth:{uid:'../other',token:{email_verified:true}}}),null);
  assert.equal(normalizeDelete({id,confirmed:true}),id);
  assert.equal(normalizeDelete({id,confirmed:true,uid:'other'}),null);
  assert.equal(normalizeDelete({id,confirmed:false}),null);
});
test('public projection strips unrelated fields and rejects non-self-reported records',()=>{
  const data={title:'Existing prescription',instructions:'',prescribedOn:'2026-11-30',createdAtMs:now,source:'self-reported',privateField:'not returned'};
  assert.deepEqual(publicRecord(id,data,now),{id,title:data.title,instructions:'',prescribedOn:data.prescribedOn,createdAtMs:now,source:'self-reported'});
  assert.equal(publicRecord(id,{...data,source:'doctor-issued'},now),null);
  assert.equal(sameRecord(data,{...data,createdAtMs:now+1}),true);
  assert.equal(sameRecord(data,{...data,title:'Changed'}),false);
});
test('rejects Firestore-reserved document IDs before storage access',()=>{
  const reserved='__reserved_record_123456__';
  assert.equal(normalizeCreate({...sample,requestId:reserved},now),null);
  assert.equal(normalizeDelete({id:reserved,confirmed:true}),null);
  assert.equal(ownerUid({auth:{uid:'__reserved_owner__',token:{email_verified:true}}}),null);
  assert.equal(normalizeCreate({...sample,requestId:'normal_record_1234567890__'},now).requestId,'normal_record_1234567890__');
});
test('rejects owner UID control characters, including DEL and C1',()=>{
  for(const ch of ['\u007f','\u0085','\u009f']) {
    assert.equal(ownerUid({auth:{uid:'owner'+ch,token:{email_verified:true}}}),null);
  }
});
test('rejects invalid clocks without throwing or returning a record',()=>{
  const record={...sample,createdAtMs:now,source:'self-reported'};
  for(const clock of [NaN,Infinity,Number.MAX_SAFE_INTEGER,-Number.MAX_SAFE_INTEGER,8640000000000000,-1]) {
    assert.equal(normalizeCreate(sample,clock),null);
    assert.equal(publicRecord(id,record,clock),null);
  }
});
test('rejects malformed record IDs and retains next-day date allowance',()=>{
  for(const malformed of [id+'\n',id+'/',id+'\u007f']) {
    assert.equal(normalizeCreate({...sample,requestId:malformed},now),null);
    assert.equal(normalizeDelete({id:malformed,confirmed:true}),null);
  }
  assert.ok(normalizeCreate({...sample,prescribedOn:'2026-12-02'},now));
  assert.equal(normalizeCreate({...sample,prescribedOn:'2026-12-03'},now),null);
});
