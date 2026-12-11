'use strict';
const MAX=100;
const DAY=86400000;
const kinds=['bloodCare','followUp','checkUp'];
const roles=['self','family'];
const id=v=>typeof v==='string'&&/^[a-f0-9]{48}$/.test(v);
const text=(v,max)=>typeof v==='string'&&v.trim().length>0&&v.length<=max&&!/[\x00-\x1f\x7f-\x9f\u2028\u2029]/.test(v);
const day=v=>typeof v==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(v)&&Number.isFinite(Date.parse(v+'T00:00:00Z'))&&new Date(v+'T00:00:00Z').toISOString().slice(0,10)===v;
function normalize(d,now=Date.now(),newPlan=true){
  if(!d||typeof d!=='object'||Array.isArray(d)||!id(d.id)||!kinds.includes(d.kind)||!roles.includes(d.role)||
     !text(d.label,40)||!Array.isArray(d.dates)||d.dates.length<1||d.dates.length>12||
     !d.dates.every(day)||new Set(d.dates).size!==d.dates.length)return null;
  if(d.role==='self'&&d.label!=='Self')return null;
  if(newPlan){
    const start=new Date(now-DAY).toISOString().slice(0,10),end=new Date(now+731*DAY).toISOString().slice(0,10);
    if(d.dates.some(v=>v<start||v>end))return null;
  }
  return {id:d.id,kind:d.kind,role:d.role,label:d.label.trim(),dates:[...d.dates].sort()};
}
function verifiedUid(req){
  const u=req?.auth?.uid;
  return req?.auth?.token?.email_verified===true&&typeof u==='string'&&u.length>=1&&u.length<=128&&
    !/[/\x00-\x1f\x7f]/.test(u)&&u!=='.'&&u!=='..'&&!(u.startsWith('__')&&u.endsWith('__'))?u:null;
}
function privateCarePlanner(db,https=require('firebase-functions/v2/https')){
  // Keep pure policy helpers importable without the Firebase runtime in unit tests.
  const {onCall,HttpsError}=https;
  function requireOwner(req){const u=verifiedUid(req);if(!u)throw new HttpsError('permission-denied','Verified account required.');return u;}
  const opts={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
  const records=u=>db.collection('privateCarePlansV1').doc(u).collection('plans');
  const save=onCall(opts,async req=>{
    const u=requireOwner(req),d=req.data;
    if(!d||Object.keys(d).length!==6||d.consent!==true||!['id','kind','role','label','dates','consent'].every(k=>Object.hasOwn(d,k)))throw new HttpsError('invalid-argument','Review and consent to the care plan.');
    // Validate shape first; the date window applies only to a new write.
    const now=Date.now(),plan=normalize(d,now,false);
    if(!plan)throw new HttpsError('invalid-argument','Enter confirmed appointment dates.');
    const collection=records(u),ref=collection.doc(plan.id);
    return db.runTransaction(async tx=>{
      const old=await tx.get(ref);
      if(old.exists){
        const existing=normalize(old.data(),Date.now(),false);
        if(!existing||JSON.stringify(existing)!==JSON.stringify(plan))throw new HttpsError('already-exists','Plan identifier already used.');
        return {plan:existing};
      }
      if(!normalize(plan,now))throw new HttpsError('invalid-argument','Enter confirmed appointment dates.');
      const list=await tx.get(collection.limit(MAX));
      if(list.size>=MAX)throw new HttpsError('resource-exhausted','Care plan limit reached.');
      tx.create(ref,{...plan,createdAtMs:Date.now()});
      return {plan};
    });
  });
  const list=onCall(opts,async req=>{
    const u=requireOwner(req);
    if(req.data&&Object.keys(req.data).length)throw new HttpsError('invalid-argument','Unexpected parameters.');
    const snap=await records(u).orderBy('createdAtMs','desc').limit(MAX).get();
    const plans=snap.docs.map(d=>normalize(d.data(),Date.now(),false));
    if(plans.some(p=>!p))throw new HttpsError('failed-precondition','Care plans unavailable.');
    return {plans};
  });
  const remove=onCall(opts,async req=>{
    const u=requireOwner(req),d=req.data;
    if(!d||Object.keys(d).length!==2||!id(d.id)||d.confirmed!==true)throw new HttpsError('invalid-argument','Confirm plan deletion.');
    await records(u).doc(d.id).delete();
    return {deleted:true};
  });
  return {savePrivateCarePlanV1:save,listPrivateCarePlansV1:list,deletePrivateCarePlanV1:remove};
}
module.exports={privateCarePlanner,normalize,verifiedUid};
