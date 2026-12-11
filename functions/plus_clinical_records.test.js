const test=require('node:test');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const {runInThisContext}=require('node:vm');
class FixtureError extends Error {constructor(code,message){super(message);this.code=code;}}
const mod={exports:{}};
runInThisContext('(function(require,module){'+readFileSync(join(__dirname,'plus_clinical_records.js'),'utf8')+'\n})')(name=>{
  if(name==='firebase-functions/v2/https')return {onCall:(_,handler)=>handler,HttpsError:FixtureError};
  if(name==='firebase-admin/firestore')return {FieldValue:{serverTimestamp:()=>null}};
  return require(name);
},mod);
const author={name:'Example clinician',facility:'Example hospital',council:'EXAMPLE',registrationNumber:'SYNTHETIC-1'};
const valid={kind:'report',title:'Synthetic report',body:'Synthetic record',author,sequence:1,createdMs:1760000000000};
const record=(id,data)=>({id,data:()=>data});
const request=uid=>({auth:{uid,token:{email_verified:true}},data:{appointmentId:'visit'}});
function fixture(docs){
  const data={appointmentRequestsV1:{patientUid:'patient',providerUid:'doctor',slotId:'slot'},appointmentSlotsV1:{organizationId:'hospital',providerUid:'doctor'},appointmentClinicalRecordsV1:{patientUid:'patient',providerUid:'doctor',organizationId:'hospital',enabled:false}};
  let queryReads=0;
  const db={collection(name){return {doc(){return {data:()=>data[name],collection(sub){assert.equal(sub,'records');return {orderBy(key,order){assert.equal(key,'sequence');assert.equal(order,'asc');return {limit(n){assert.equal(n,50);return {isQuery:true};}};}};}};}};},runTransaction(fn){return fn({async get(ref){if(ref.isQuery){queryReads++;return {docs};}return ref;}});}};
  return {api:mod.exports(db),reads:()=>queryReads};
}
test('patient read projects only approved author and record fields',async()=>{
  const {api}=fixture([record('record1',{...valid,privateField:'private',author:{...author,privatePhone:'private',internal:{token:'private'}}})]);
  const result=await api.listClinicalRecordsV1(request('patient'));
  assert.deepEqual(result.records,[{id:'record1',...valid}]);
  assert.equal(result.omittedCount,0);
  assert.equal(result.consentEnabled,false);
  assert.equal(result.canIssue,false);
});
test('malformed rows are isolated and explicitly counted without hiding valid rows',async()=>{
  const malformed=[null,{...valid,kind:'unknown'},{...valid,author:null},{...valid,author:{...author,name:{private:'value'}}},{...valid,title:''},{...valid,body:'\0bad'},{...valid,sequence:0},{...valid,sequence:51},{...valid,createdMs:NaN},{...valid,createdMs:253402300800000}];
  const docs=malformed.map((r,i)=>record('bad'+i,r));
  docs.push(record('../bad',valid),record('record1',valid),record('record2',{...valid,kind:'prescription',sequence:2}));
  const result=await fixture(docs).api.listClinicalRecordsV1(request('patient'));
  assert.deepEqual(result.records.map(r=>r.id),['record1','record2']);
  assert.equal(result.omittedCount,malformed.length+1);
});
test('unrelated user cannot query clinical records',async()=>{
  const {api,reads}=fixture([record('record1',valid)]);
  await assert.rejects(api.listClinicalRecordsV1(request('other')),e=>e.code==='permission-denied');
  assert.equal(reads(),0);
});
