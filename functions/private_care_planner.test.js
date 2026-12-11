const {test}=require('node:test');
const assert=require('node:assert/strict');
const {privateCarePlanner,normalize,verifiedUid}=require('./private_care_planner');
const now=Date.parse('2026-12-02T12:00:00Z');
const p={id:'a'.repeat(48),kind:'bloodCare',role:'self',label:'Self',dates:['2027-01-01','2026-12-20']};
test('normalizes explicitly selected dates without inventing clinical intervals',()=>{
  assert.deepEqual(normalize(p,now).dates,['2026-12-20','2027-01-01']);
  for(const dates of [[],['2027-02-30'],['2026-11-01'],['2030-01-01'],['2027-01-01','2027-01-01']])assert.equal(normalize({...p,dates},now),null);
  assert.equal(normalize({...p,role:'self',label:'Other'},now),null);
  assert.equal(normalize({...p,role:'family',label:'Family member 1'},now).role,'family');
  assert.equal(normalize(p,Date.parse('2028-01-01'),false).dates.length,2);
});
test('verified owner is taken from authentication only',()=>{
  assert.equal(verifiedUid({auth:{uid:'account',token:{email_verified:true}},data:{uid:'other'}}),'account');
  assert.equal(verifiedUid({auth:{uid:'account',token:{email_verified:false}}}),null);
  assert.equal(verifiedUid({auth:{uid:'a/b',token:{email_verified:true}}}),null);
});

// Exercise the real callable handler using an isolated synthetic transaction adapter.
function fixture(){
  const historical={...p,dates:['2000-01-01']};
  const rows=new Map([[`owner/${p.id}`,{...historical,createdAtMs:1}]]);
  let writes=0,quotaReads=0;
  const db={collection:name=>{
    assert.equal(name,'privateCarePlansV1');
    return {doc:uid=>({collection:name=>{
      assert.equal(name,'plans');
      return {doc:id=>({key:`${uid}/${id}`}),limit:()=>({uid})};
    }})};
  },runTransaction:fn=>fn({get:async ref=>{
    if(ref.key)return {exists:rows.has(ref.key),data:()=>rows.get(ref.key)};
    quotaReads++;
    return {size:[...rows.keys()].filter(k=>k.startsWith(`${ref.uid}/`)).length};
  },create:(ref,data)=>{assert.equal(rows.has(ref.key),false);writes++;rows.set(ref.key,data);}})};
  class HttpsError extends Error{constructor(code,message){super(message);this.code=code;}}
  const {savePrivateCarePlanV1:save}=privateCarePlanner(db,{onCall:(_opts,fn)=>fn,HttpsError});
  const request=(data,uid='owner',verified=true)=>({auth:{uid,token:{email_verified:verified}},data:{...data,consent:true}});
  return {historical,save,request,counts:()=>({writes,quotaReads})};
}
test('identical historical retry returns stored plan without a write or quota read',async()=>{
  const f=fixture();
  assert.deepEqual(await f.save(f.request(f.historical)),{plan:f.historical});
  assert.deepEqual(f.counts(),{writes:0,quotaReads:0});
});
test('new historical plans and another owner retry remain invalid',async()=>{
  const f=fixture();
  await assert.rejects(f.save(f.request({...f.historical,id:'b'.repeat(48)})),{code:'invalid-argument'});
  await assert.rejects(f.save(f.request(f.historical,'other')),{code:'invalid-argument'});
  assert.deepEqual(f.counts(),{writes:0,quotaReads:0});
});
test('changed existing plan, missing consent and unverified owner are rejected',async()=>{
  const f=fixture();
  await assert.rejects(f.save(f.request({...f.historical,kind:'checkUp'})),{code:'already-exists'});
  const req=f.request(f.historical);req.data.consent=false;
  await assert.rejects(f.save(req),{code:'invalid-argument'});
  await assert.rejects(f.save(f.request(f.historical,'owner',false)),{code:'permission-denied'});
  assert.deepEqual(f.counts(),{writes:0,quotaReads:0});
});
test('new valid plan writes once and retry does not consume quota again',async()=>{
  const f=fixture();
  const plan={...p,id:'b'.repeat(48),dates:[new Date(Date.now()+86400000).toISOString().slice(0,10)]};
  assert.deepEqual(await f.save(f.request(plan)),{plan});
  assert.deepEqual(await f.save(f.request(plan)),{plan});
  assert.deepEqual(f.counts(),{writes:1,quotaReads:1});
});
