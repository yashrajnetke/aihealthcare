const {test} = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {runInThisContext} = require('node:vm');

// Isolate callable transport and storage; run the actual inbox and policy code.
// The real Firestore transaction/transport tests are separate emulator gates.
class FixtureHttpsError extends Error {
  constructor(code,message) {super(message); this.code=code;}
}
const source = readFileSync(join(__dirname,'appointment_inbox.js'),'utf8');
const mod = {exports:{}};
runInThisContext('(function(require,module){'+source+'\n})')((name)=>{
  if (name==='firebase-functions/v2/https') return {onCall:(_,handler)=>handler,HttpsError:FixtureHttpsError};
  if (name==='firebase-admin/firestore') return {FieldValue:{serverTimestamp:()=>({toMillis:()=>123})}};
  return require(name);
},mod);
const {appointmentInboxFunctions,queueAppointmentNotice} = mod.exports;
const id='booking_requested';
function fixture() {
  const records = new Map();
  let writes=0,reads=0;
  const key=(uid,id)=>uid+'/'+id;
  const snapshot=(uid,id)=>({id,exists:records.has(key(uid,id)),data:()=>records.get(key(uid,id))});
  function events(uid) {
    return {doc(id){return {uid,id};},orderBy(field,order){
      assert.equal(field,'createdAt'); assert.equal(order,'desc');
      return {limit(n){assert.equal(n,50);return {async get(){
        reads++;
        return {docs:[...records.keys()].filter(k=>k.startsWith(uid+'/')).map(k=>snapshot(uid,k.slice(uid.length+1)))};
      }};}};
    }};
  }
  const db={collection(name){
    assert.equal(name,'appointmentInboxV1');
    return {doc(uid){return {collection(name){assert.equal(name,'events');return events(uid);}};}};
  },async runTransaction(fn){return fn({async get(ref){reads++;return snapshot(ref.uid,ref.id);},update(ref,data){writes++;records.set(key(ref.uid,ref.id),{...records.get(key(ref.uid,ref.id)),...data});}});}};
  const tx={create(ref,data){records.set(key(ref.uid,ref.id),data);}};
  queueAppointmentNotice(db,tx,'booking','requested','patient','provider');
  return {api:appointmentInboxFunctions(db,{}),records,counts:()=>({reads,writes})};
}
const auth=(uid)=>({uid,token:{email_verified:true}});
const denied=(promise,code)=>assert.rejects(promise,error=>error.code===code);
test('missing or malformed verified auth fails closed before accessing storage',async()=>{
  const {api,counts}=fixture();
  for(const identity of [undefined,null,{uid:'patient'},{uid:'patient',token:null},{uid:'patient',token:{email_verified:'true'}},{uid:'../patient',token:{email_verified:true}}]) {
    await denied(api.listAppointmentInboxV1({auth:identity,data:{}}),'permission-denied');
    await denied(api.markAppointmentNoticeReadV1({auth:identity,data:{id}}),'permission-denied');
  }
  assert.deepEqual(counts(),{reads:0,writes:0});
});
test('owner scope ignores caller-supplied identity and read acknowledgement is idempotent',async()=>{
  const {api,records,counts}=fixture();
  assert.deepEqual(await api.listAppointmentInboxV1({auth:auth('other'),data:{uid:'patient'}}),{events:[]});
  await denied(api.markAppointmentNoticeReadV1({auth:auth('other'),data:{id,uid:'patient'}}),'not-found');
  const request={auth:auth('patient'),data:{id,uid:'provider'}};
  assert.deepEqual(await api.markAppointmentNoticeReadV1(request),{read:true});
  assert.deepEqual(await api.markAppointmentNoticeReadV1(request),{read:true});
  assert.equal(counts().writes,1);
  assert.equal(records.get('patient/'+id).read,true);
  assert.equal(records.get('provider/'+id).read,false);
  const events=(await api.listAppointmentInboxV1({auth:auth('patient'),data:{}})).events;
  assert.equal(events.length,1);
  assert.deepEqual(Object.keys(events[0]).sort(),['appointmentId','createdMs','id','read','role','state']);
});
