const {test}=require('node:test');
const assert=require('node:assert/strict');
const {normalize,verifiedUid}=require('./private_care_planner');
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
