const {createHash}=require('node:crypto');
const id=v=>typeof v==='string'&&v.length>=1&&v.length<=128&&!/[^A-Za-z0-9_-]/.test(v);
const sessionSeconds=8*60*60;
const validClock=now=>Number.isSafeInteger(now)&&now>=0;
function strongSession(auth,now=Date.now()) {
  if(!validClock(now))return false;
  const t=auth?.token, time=Math.floor(now/1000);
  return id(auth?.uid)&&t?.email_verified===true&&t.firebase?.sign_in_second_factor==='totp'&&
    Number.isSafeInteger(t.auth_time)&&t.auth_time>0&&t.auth_time<=time&&time-t.auth_time<sessionSeconds;
}
function activeGrant(m,auth,now=Date.now()) {
  return strongSession(auth,now)&&m?.active===true&&id(m.organizationId)&&Number.isSafeInteger(m.accessUntilMs)&&m.accessUntilMs>now&&
    Number.isSafeInteger(m.minAuthTime)&&m.minAuthTime>=0&&auth.token.auth_time>=m.minAuthTime&&
    ((m.role==='hospital'&&['doctor','bedManager'].includes(m.duty))||(m.role==='bloodBank'&&m.duty==='stockManager'));
}
function doctorApproved(c,org,now=Date.now()) {
  return validClock(now)&&id(org)&&c?.status==='approved'&&c.organizationId===org&&id(c.hospitalReviewer)&&id(c.platformReviewer)&&
    c.hospitalReviewer!==c.platformReviewer&&Number.isSafeInteger(c.validUntilMs)&&c.validUntilMs>now;
}
const normalized=v=>typeof v==='string'?v.trim().toUpperCase():null;
function credentialInput(d) {
  const council=normalized(d?.council),number=normalized(d?.registrationNumber);
  if(!council||council.length>80||!/^[A-Z0-9 .-]+$/.test(council)||!number||number.length>80||!/^[A-Z0-9 /.-]+$/.test(number)||d.consent!==true)return null;
  return {council,registrationNumber:number,licenseKey:createHash('sha256').update(JSON.stringify([council,number])).digest('hex')};
}
module.exports={id,strongSession,activeGrant,doctorApproved,credentialInput};
