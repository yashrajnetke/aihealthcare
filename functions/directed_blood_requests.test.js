const test = require('node:test');
const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {runInThisContext} = require('node:vm');
class FixtureError extends Error {
  constructor(code,message) {super(message);this.code=code;}
}
const id = v => typeof v==='string' && /^[A-Za-z0-9_-]+$/.test(v);
const mod = {exports:{}};
const source = readFileSync(join(__dirname,'directed_blood_requests.js'),'utf8');
runInThisContext('(function(require,module){'+source+'\n})')(name=>{
  if(name==='firebase-functions/v2/https')return {onCall:(_,fn)=>fn,HttpsError:FixtureError};
  if(name==='firebase-admin/firestore')return {FieldValue:{serverTimestamp:()=>0}};
  if(name==='./master_provider_policy')return {id,groups:['O+'],components:['wholeBlood']};
  if(name==='./hospital_bed_policy')return {uid:id,city:v=>v,hospital:()=>true,requestId:(u,t)=>u+'_'+t};
  if(name==='./plus_access_policy')return {};
  return require(name);
},mod);
const day = offset => new Date(Date.now()+offset*86400000).toISOString().slice(0,10);
function fixture(counter) {
  const data=new Map([['verifiedBloodBanksV1/bank',{cityKey:'pune',name:'Fixture bank',phone:'000'}]]);
  const quota='directedBloodRequestQuotaV1/patient';
  if(counter!==undefined)data.set(quota,counter);
  let writes=0;
  const db={collection:name=>({doc:id=>({id,key:name+'/'+id})}),runTransaction:fn=>fn({
    get:async ref=>({exists:data.has(ref.key),data:()=>data.get(ref.key)}),
    create:(ref,v)=>{assert.ok(!data.has(ref.key));writes++;data.set(ref.key,v);},
    set:(ref,v)=>{writes++;data.set(ref.key,v);}
  })};
  const create=mod.exports(db).createDirectedBloodRequestV1;
  const req={auth:{uid:'patient',token:{email_verified:true}},data:{organizationId:'bank',token:'a'.repeat(24),bloodGroup:'O+',component:'wholeBlood',units:1,consent:true}};
  return {call:()=>create(req),data,quota,writes:()=>writes};
}
test('future or malformed persisted daily quotas fail closed without writes',async()=>{
  for(const counter of [{day:day(1),count:5},{day:'invalid',count:5},{count:5},{day:day(-1),count:'5'},{day:day(0),count:-1}]){
    const f=fixture(counter);
    await assert.rejects(f.call(),e=>e.code==='unavailable');
    assert.equal(f.writes(),0);
    assert.deepEqual(f.data.get(f.quota),counter);
  }
});
test('new and expired valid quotas start at one; current count increments',async()=>{
  for(const [counter,expected] of [[undefined,1],[{day:day(-1),count:5},1],[{day:day(0),count:3},4]]){
    const f=fixture(counter);
    assert.equal((await f.call()).state,'requested');
    assert.equal(f.data.get(f.quota).count,expected);
    assert.equal(f.writes(),2);
  }
});
test('daily limit is retained and retries of existing requests do not spend quota',async()=>{
  const limited=fixture({day:day(0),count:5});
  await assert.rejects(limited.call(),e=>e.code==='resource-exhausted');
  assert.equal(limited.writes(),0);
  const f=fixture({day:day(0),count:4});
  const first=await f.call();
  f.data.set(f.quota,{day:'invalid',count:5});
  assert.deepEqual(await f.call(),first);
  assert.equal(f.writes(),2);
});
