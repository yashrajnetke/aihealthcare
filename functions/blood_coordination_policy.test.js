const test=require('node:test');
const assert=require('node:assert/strict');
const {MAX_AGE,activeFacility,validRequestInput,isOpen,donorMatches,visibleRequest}=require('./blood_coordination_policy');
const now=1800000000000;
const details={facilityId:'hospital_1',bloodGroup:'O+',component:'redCells',units:3};
const facility={name:'Example hospital',cityKey:'pune',active:true};
const request={...details,cityKey:'pune',state:'open',createdAtMs:now-1000,expiresAtMs:now-1000+MAX_AGE,confirmedUnits:1};
const donor={cityKey:'pune',bloodGroup:'O+',updatedAt:{toMillis:()=>now-1000}};
test('strict request validation rejects patient data and malformed counts',()=>{
  assert.equal(validRequestInput(details),true);
  for(const d of [{...details,patientName:'private'},{...details,units:0},{...details,units:1.5},{...details,units:21},{...details,bloodGroup:'unknown'},{...details,component:'unknown'},{...details,facilityId:'../a'}])
    assert.equal(validRequestInput(d),false);
});
test('expired or closed requests and invalid fulfilment counts are rejected',()=>{
  assert.equal(isOpen(request,now),true);
  assert.equal(isOpen(request,request.expiresAtMs),false);
  for(const r of [{...request,state:'fulfilled'},{...request,confirmedUnits:3},{...request,confirmedUnits:-1},{...request,confirmedUnits:undefined}])
    assert.equal(isOpen(r,now),false);
});
test('only recent self-reported exact city and group listings match; not medical eligibility',()=>{
  assert.equal(donorMatches(donor,request,now),true);
  for(const d of [{...donor,cityKey:'mumbai'},{...donor,bloodGroup:'O-'},{...donor,updatedAt:{toMillis:()=>now-7*MAX_AGE}},{...donor,updatedAt:{toMillis:()=>now+1}},{...donor,updatedAt:{toMillis:'invalid'}}])
    assert.equal(donorMatches(d,request,now),false);
});
test('only active facility requests projected without private identifiers',()=>{
  assert.equal(activeFacility(facility),true);
  const view=visibleRequest('req1',{...request,patientUid:'private'},facility,now);
  assert.deepEqual(view,{requestId:'req1',facilityName:'Example hospital',city:'pune',bloodGroup:'O+',component:'redCells',units:3,confirmedUnits:1,expiresAtMs:request.expiresAtMs});
  assert.equal(visibleRequest('req1',request,{...facility,active:false},now),null);
  assert.equal(visibleRequest('req1',request,{...facility,cityKey:'mumbai'},now),null);
});

test('malformed donor timestamps are skipped without interrupting valid matches',()=>{
  const malformed=[undefined,null,now,{}, {toMillis:()=>{throw new Error('invalid timestamp');}},
    {toMillis:()=>NaN},{toMillis:()=>Infinity},{toMillis:()=>now-0.5}];
  const listings=[...malformed.map(updatedAt=>({...donor,updatedAt})),donor];
  assert.deepEqual(listings.filter(d=>donorMatches(d,request,now)),[donor]);
});
test('invalid clocks and nonpositive timestamps cannot produce open requests or matches',()=>{
  for(const clock of [NaN,Infinity,now+0.5,String(now),0,-1]){
    assert.equal(isOpen(request,clock),false);
    assert.equal(donorMatches(donor,request,clock),false);
  }
  const earlyRequest={...request,createdAtMs:0,expiresAtMs:MAX_AGE};
  assert.equal(isOpen(earlyRequest,1000),false);
  const validEarlyRequest={...request,createdAtMs:1,expiresAtMs:1+MAX_AGE};
  for(const stamp of [0,-1])
    assert.equal(donorMatches({...donor,updatedAt:{toMillis:()=>stamp}},validEarlyRequest,1000),false);
});
