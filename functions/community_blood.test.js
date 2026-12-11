const {test}=require('node:test');
const assert=require('node:assert/strict');
const {fresh,freshMillis}=require('./community_blood');
const now=1700000000000, week=7*86400000;
const listing=at=>({updatedAt:{toMillis:()=>at}});

test('donor listings retain the strict seven-day freshness boundary',()=>{
  assert.equal(fresh(listing(now),now),true);
  assert.equal(fresh(listing(now-week+1),now),true);
  assert.equal(fresh(listing(now-week),now),false);
  assert.equal(fresh(listing(now+1),now),false);
});
test('malformed timestamp conversions fail closed without throwing',()=>{
  for(const value of [null,{}, {updatedAt:{toMillis:4}},
    {updatedAt:{toMillis(){throw new Error('invalid timestamp');}}}]){
    assert.equal(fresh(value,now),false);
  }
  for(const at of [0,-1,now-0.5,NaN,Infinity,String(now)]){
    assert.equal(fresh(listing(at),now),false);
  }
});
test('timestamp conversion occurs once and invalid clocks fail closed',()=>{
  let calls=0;
  assert.equal(fresh({updatedAt:{toMillis(){calls++;return now;}}},now),true);
  assert.equal(calls,1);
  for(const clock of [NaN,Infinity,0,-1,now+0.5,String(now)]){
    assert.equal(fresh(listing(now),clock),false);
  }
});
test('approximate donor area timestamps must be recent, positive and not future',()=>{
  assert.equal(freshMillis(now,now),true);
  assert.equal(freshMillis(now-week+1,now),true);
  for(const at of [0,-1,now+1,now-week,NaN,Infinity,null,undefined,String(now),now-0.5]){
    assert.equal(freshMillis(at,now),false);
  }
});
