const {test} = require('node:test');
const assert = require('node:assert/strict');
const {recoverActiveRequest} = require('./appointment_retry');
const slot = {requestId:'request1',providerUid:'doctor1',startMs:1000,state:'requested'};
const record = {patientUid:'patient1',slotId:'slot1',providerUid:'doctor1',startMs:1000,state:'requested'};
test('same patient recovers a requested or confirmed slot without a duplicate', () => {
  assert.deepEqual(recoverActiveRequest('slot1',slot,record,'patient1'),{id:'request1',state:'requested'});
  assert.deepEqual(recoverActiveRequest('slot1',{...slot,state:'confirmed'},{...record,state:'confirmed'},'patient1'),{id:'request1',state:'confirmed'});
});
test('other patients and inconsistent records cannot recover a request', () => {
  assert.equal(recoverActiveRequest('slot1',slot,record,'patient2'),null);
  for (const change of [{slotId:'slot2'},{providerUid:'doctor2'},{startMs:2000},{state:'confirmed'}]) {
    assert.equal(recoverActiveRequest('slot1',slot,{...record,...change},'patient1'),null);
  }
  for (const change of [{state:'available'},{state:'canceled'},{requestId:'../x'}]) {
    assert.equal(recoverActiveRequest('slot1',{...slot,...change},record,'patient1'),null);
  }
  assert.equal(recoverActiveRequest('slot1',slot,null,'patient1'),null);
});
