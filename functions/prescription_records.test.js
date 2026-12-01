'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {createPrescriptionHandlers, firestorePrescriptionStore, RecordError, MAX_RECORDS}=require('./prescription_records');
const now=Date.parse('2026-12-01T12:00:00Z');
const id='test_record_1234567890';
const auth=(uid='patient1',verified=true)=>({uid,token:{email_verified:verified}});
const payload={requestId:id,title:'Existing prescription',instructions:'',prescribedOn:'2026-11-30',consent:true};
// Isolated in-memory Firestore API fixture: verifies the real store paths and transaction calls;
// not a substitute for Firestore emulator concurrency testing.
function fixture(){
  const documents=new Map();
  const paths=[];
  const snap=path=>({exists:documents.has(path),data:()=>documents.get(path)});
  function collection(path){
    const rows=limit=>[...documents].filter(([key])=>key.startsWith(path+'/')).slice(0,limit)
      .map(([key,value])=>({id:key.split('/').pop(),data:()=>value}));
    return {doc:key=>document(path+'/'+key),limit:limit=>({query:true,rows:()=>rows(limit)}),
      orderBy:()=>({limit:limit=>({get:async()=>({docs:rows(limit)})})})};
  }
  function document(path){return {path,collection:key=>collection(path+'/'+key),delete:async()=>{paths.push(path);documents.delete(path);}}}
  const db={collection,runTransaction:async fn=>fn({
    get:async target=>target.query?{size:target.rows().length}:snap(target.path),
    create:(ref,data)=>{paths.push(ref.path);if(documents.has(ref.path))throw Error('duplicate');documents.set(ref.path,data);},
  })};
  return {handlers:createPrescriptionHandlers(firestorePrescriptionStore(db),()=>now),documents,paths};
}
test('real store uses authenticated owner path, lists only owner records, deletes only own record',async()=>{
  const {handlers,paths,documents}=fixture();
  const first=await handlers.save({auth:auth(),data:payload});
  assert.equal(first.record.title,payload.title);
  assert.deepEqual(await handlers.list({auth:auth('patient2'),data:{}}),{records:[]});
  await handlers.remove({auth:auth('patient2'),data:{id,confirmed:true}});
  assert.equal((await handlers.list({auth:auth(),data:{}})).records.length,1);
  assert.equal(documents.has('prescriptionRecordsV1/patient1/records/'+id),true);
  assert.equal(paths[0],'prescriptionRecordsV1/patient1/records/'+id);
  await handlers.remove({auth:auth(),data:{id,confirmed:true}});
  assert.deepEqual(await handlers.list({auth:auth(),data:{}}),{records:[]});
});
test('idempotent retry does not overwrite different content or duplicate records',async()=>{
  const {handlers,documents}=fixture();
  const first=await handlers.save({auth:auth(),data:payload});
  assert.deepEqual(await handlers.save({auth:auth(),data:payload}),first);
  assert.equal(documents.size,1);
  await assert.rejects(handlers.save({auth:auth(),data:{...payload,title:'Different'}}),{code:'already-exists'});
});
test('rejects unauthorized calls and injected owner fields before storage',async()=>{
  const {handlers,documents}=fixture();
  for(const call of ['save','list','remove']) await assert.rejects(handlers[call]({auth:auth('patient1',false),data:payload}),{code:'permission-denied'});
  await assert.rejects(handlers.save({auth:auth(),data:{...payload,owner:'patient2'}}),{code:'invalid-argument'});
  await assert.rejects(handlers.list({auth:auth(),data:{uid:'patient2'}}),{code:'invalid-argument'});
  await assert.rejects(handlers.remove({auth:auth(),data:{id,confirmed:false}}),{code:'invalid-argument'});
  assert.equal(documents.size,0);
});
test('new record is denied at per-account cap, existing retry still works',async()=>{
  const {handlers,documents}=fixture();
  for(let n=0;n<MAX_RECORDS;n++) {
    const recordId='test_record_'+String(n).padStart(10,'0');
    await handlers.save({auth:auth(),data:{...payload,requestId:recordId}});
  }
  await assert.rejects(handlers.save({auth:auth(),data:payload}),{code:'resource-exhausted'});
  assert.equal(documents.size,MAX_RECORDS);
  await handlers.save({auth:auth(),data:{...payload,requestId:'test_record_0000000000'}});
  assert.equal(documents.size,MAX_RECORDS);
});
