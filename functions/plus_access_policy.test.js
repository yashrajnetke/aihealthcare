const {test}=require('node:test');
const assert=require('node:assert/strict');
const p=require('./plus_access_policy');
const now=1700000000000, seconds=now/1000;
const auth={uid:'doctor1',token:{email_verified:true,auth_time:seconds,firebase:{sign_in_second_factor:'totp'}}};
test('only verified authenticator sessions within eight hours pass',()=>{
  assert.equal(p.strongSession(auth,now),true);
  for(const token of [{...auth.token,email_verified:false},{...auth.token,firebase:{}},{...auth.token,firebase:{sign_in_second_factor:'phone'}},{...auth.token,auth_time:seconds-28800},{...auth.token,auth_time:seconds+1}])
    assert.equal(p.strongSession({...auth,token},now),false);
  assert.equal(p.strongSession(null,now),false);
});
test('active grants expire and reject pre-revocation sessions and inappropriate roles',()=>{
  const m={active:true,role:'hospital',duty:'doctor',organizationId:'h1',accessUntilMs:now+1,minAuthTime:seconds};
  assert.equal(p.activeGrant(m,auth,now),true);
  for(const changes of [{active:false},{accessUntilMs:now},{minAuthTime:seconds+1},{duty:'stockManager'},{duty:null}])
    assert.equal(p.activeGrant({...m,...changes},auth,now),false);
});
test('doctor approval requires two distinct reviewers and unexpired credentials at assigned hospital',()=>{
  const c={status:'approved',organizationId:'h1',hospitalReviewer:'r1',platformReviewer:'r2',validUntilMs:now+1};
  assert.equal(p.doctorApproved(c,'h1',now),true);
  for(const changes of [{status:'pendingPlatformReview'},{platformReviewer:'r1'},{validUntilMs:now},{organizationId:'h2'}])
    assert.equal(p.doctorApproved({...c,...changes},'h1',now),false);
});
test('registration input is normalized and requires consent',()=>{
  const d={council:'  example council ',registrationNumber:'ab-123',consent:true};
  const row=p.credentialInput(d);
  assert.equal(row.council,'EXAMPLE COUNCIL');
  assert.equal(row.licenseKey,p.credentialInput({...d,council:'EXAMPLE COUNCIL',registrationNumber:'AB-123'}).licenseKey);
  assert.equal(p.credentialInput({...d,consent:false}),null);
});
test('grant denies missing, malformed, expired and unverified authentication',()=>{
  const m={active:true,role:'hospital',duty:'doctor',organizationId:'h1',accessUntilMs:now+1,minAuthTime:0};
  for(const invalid of [null,{}, {uid:'doctor1',token:{}}, {...auth,token:{...auth.token,email_verified:false}}, {...auth,token:{...auth.token,auth_time:seconds-28800}}, {...auth,token:{...auth.token,auth_time:String(seconds)}}]) {
    assert.equal(p.activeGrant(m,invalid,now),false);
  }
  assert.equal(p.activeGrant(m,auth,now),true);
  assert.equal(p.activeGrant({...m,duty:'bedManager'},auth,now),true);
  assert.equal(p.activeGrant({...m,role:'bloodBank',duty:'stockManager'},auth,now),true);
});
test('access policies reject malformed clocks and organization identifiers',()=>{
  const m={active:true,role:'hospital',duty:'doctor',organizationId:'h1',accessUntilMs:now+1,minAuthTime:seconds};
  const c={status:'approved',organizationId:'h1',hospitalReviewer:'r1',platformReviewer:'r2',validUntilMs:now+1};
  for(const invalid of [null,String(now),NaN,Infinity,-1,now+0.5]) {
    assert.equal(p.strongSession(auth,invalid),false);
    assert.equal(p.activeGrant(m,auth,invalid),false);
    assert.equal(p.doctorApproved(c,'h1',invalid),false);
  }
  for(const org of [undefined,null,'','../other','h1\n']) {
    assert.equal(p.doctorApproved({...c,organizationId:org},org,now),false);
  }
  assert.equal(p.doctorApproved(c,'h1',now),true);
});
