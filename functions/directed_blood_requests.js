// Explicit patient-to-bank review requests. Not emergency dispatch or blood allocation.
const {onCall,HttpsError}=require('firebase-functions/v2/https');
const {FieldValue}=require('firebase-admin/firestore');
const {id,groups,components}=require('./master_provider_policy');
const {uid,city,hospital:verifiedOrganization,requestId}=require('./hospital_bed_policy');
const access=require('./plus_access_policy');
const {quotaCount}=require('./request_policy');
const options={region:'us-central1',maxInstances:2,concurrency:10,timeoutSeconds:30};
const view=(id,r)=>({id,organizationId:r.organizationId,bankName:r.bankName,phone:r.phone,bloodGroup:r.bloodGroup,component:r.component,units:r.units,state:r.state,createdMs:r.createdMs,updatedMs:r.updatedMs});
module.exports=function(db){
  const banks=db.collection('verifiedBloodBanksV1'),records=db.collection('directedBloodRequestsV1'),quota=db.collection('directedBloodRequestQuotaV1'),audit=db.collection('masterProviderAuditV1');
  function actor(req){
    if(!uid(req?.auth?.uid)||req.auth.token?.email_verified!==true)throw new HttpsError('permission-denied','Verified email required.');
    return req.auth.uid;
  }
  async function staff(req,tx){
    const u=actor(req);
    if(!access.strongSession(req.auth))throw new HttpsError('permission-denied','Authenticator required.');
    const get=ref=>tx?tx.get(ref):ref.get();
    const g=(await get(db.collection('masterProviderMembersV1').doc(u))).data();
    if(!access.activeGrant(g,req.auth)||g.role!=='bloodBank'||g.duty!=='stockManager')throw new HttpsError('permission-denied','Approved blood bank staff required.');
    const b=(await get(banks.doc(g.organizationId))).data();
    if(!b||!verifiedOrganization(b,b.cityKey))throw new HttpsError('permission-denied','Blood bank unavailable.');
    return g.organizationId;
  }
  const listDirectedBloodBanksV1=onCall(options,async req=>{
    actor(req); const area=city(req.data?.city);
    if(!area)throw new HttpsError('invalid-argument','Valid city required.');
    const snap=await banks.where('cityKey','==',area).limit(30).get();
    return {banks:snap.docs.filter(d=>verifiedOrganization(d.data(),area)).map(d=>({organizationId:d.id,bankName:d.data().name,phone:d.data().phone}))};
  });
  const createDirectedBloodRequestV1=onCall(options,async req=>{
    const patientUid=actor(req),d=req.data??{};
    if(!id(d.organizationId)||!id(d.token)||d.token.length<20||!groups.includes(d.bloodGroup)||!components.includes(d.component)||!Number.isSafeInteger(d.units)||d.units<1||d.units>20||d.consent!==true)
      throw new HttpsError('invalid-argument','Select bank, group, component, units and consent.');
    const ref=records.doc(requestId(patientUid,d.token));
    return db.runTransaction(async tx=>{
      const [existing,bank,counter]=await Promise.all([tx.get(ref),tx.get(banks.doc(d.organizationId)),tx.get(quota.doc(patientUid))]);
      if(existing.exists){
        const r=existing.data();
        if(r.patientUid!==patientUid||['organizationId','bloodGroup','component','units'].some(k=>r[k]!==d[k]))throw new HttpsError('failed-precondition','Request token reused with different details.');
        return view(ref.id,r);
      }
      const b=bank.data();
      if(!b||!verifiedOrganization(b,b.cityKey)||!city(b.cityKey))throw new HttpsError('failed-precondition','Bank not verified.');
      const now=Date.now(),day=new Date(now).toISOString().slice(0,10),q=counter.data()??{};
      let count;
      try {count=quotaCount(q,'count','day',day);}
      catch {throw new HttpsError('unavailable','Request quota temporarily unavailable.');}
      if(count>=5)throw new HttpsError('resource-exhausted','Daily limit reached.');
      const r={patientUid,organizationId:d.organizationId,bankName:b.name,phone:b.phone,bloodGroup:d.bloodGroup,component:d.component,units:d.units,state:'requested',createdMs:now,updatedMs:now,consent:true};
      tx.create(ref,{...r,createdAt:FieldValue.serverTimestamp(),updatedAt:FieldValue.serverTimestamp()});
      tx.set(quota.doc(patientUid),{day,count:count+1});
      return view(ref.id,r);
    });
  });
  const listMyDirectedBloodRequestsV1=onCall(options,async req=>{
    const u=actor(req),s=await records.where('patientUid','==',u).orderBy('createdMs','desc').limit(50).get();
    return {requests:s.docs.map(d=>view(d.id,d.data()))};
  });
  const listAssignedBloodRequestsV1=onCall(options,async req=>{
    const org=await staff(req),s=await records.where('organizationId','==',org).orderBy('createdMs','desc').limit(50).get();
    return {requests:s.docs.map(d=>view(d.id,d.data()))};
  });
  const updateDirectedBloodRequestV1=onCall(options,async req=>{
    const u=actor(req),{id:rid,action}=req.data??{};
    if(!id(rid)||!['cancel','acknowledge','decline','close'].includes(action))throw new HttpsError('invalid-argument','Invalid action.');
    const ref=records.doc(rid);
    return db.runTransaction(async tx=>{
      const r=(await tx.get(ref)).data();
      if(!r)throw new HttpsError('permission-denied','Request unavailable.');
      let state;
      if(action==='cancel'){
        if(r.patientUid!==u)throw new HttpsError('permission-denied','Request unavailable.');
        if(['requested','acknowledged'].includes(r.state))state='canceled';
      }else{
        const org=await staff(req,tx);
        if(r.organizationId!==org)throw new HttpsError('permission-denied','Request unavailable.');
        if(r.state==='requested'&&action==='acknowledge')state='acknowledged';
        if(r.state==='requested'&&action==='decline')state='declined';
        if(r.state==='acknowledged'&&action==='close')state='closed';
      }
      if(!state)throw new HttpsError('failed-precondition','Request already changed.');
      const updatedMs=Math.max(Date.now(),r.updatedMs+1);
      tx.update(ref,{state,updatedMs,updatedAt:FieldValue.serverTimestamp()});
      tx.create(audit.doc(),{organizationId:r.organizationId,actorUid:u,action:'bloodRequestState',target:rid,previousState:r.state,newState:state,createdAt:FieldValue.serverTimestamp()});
      return view(rid,{...r,state,updatedMs});
    });
  });
  return {listDirectedBloodBanksV1,createDirectedBloodRequestV1,listMyDirectedBloodRequestsV1,listAssignedBloodRequestsV1,updateDirectedBloodRequestV1};
};
