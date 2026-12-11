'use strict';
const {Timestamp}=require('firebase-admin/firestore');
const {onSchedule}=require('firebase-functions/v2/scheduler');
const {getMessaging}=require('firebase-admin/messaging');
const {validToken}=require('./community_blood');
const validPatientUid=uid=>typeof uid==='string'&&uid.length>0&&uid.length<=128&&
  uid!=='.'&&uid!=='..'&&!/[\/\x00-\x1f\x7f]/.test(uid);
// A successful claim removes the scheduled occurrence. Never send a late reminder
// after the appointment has started or for a canceled appointment.
async function deliverDue(db, now=Date.now(),send=msg=>getMessaging().send(msg)){
  const rows=await db.collection('appointmentRequestsV1').where('reminderMs','>',0).where('reminderMs','<=',now).orderBy('reminderMs').limit(100).get();
  for(const row of rows.docs){
    const job=await db.runTransaction(async tx=>{
      const r=(await tx.get(row.ref)).data();
      if(!r?.reminderMs||r.reminderMs>now)return;
      const good=r.kind==='donation'&&r.state==='confirmed'&&Number.isSafeInteger(r.startMs)&&r.startMs>now&&validPatientUid(r.patientUid);
      const token=good?(await tx.get(db.collection('privateBloodPushV1').doc(r.patientUid))).data()?.token:null;
      tx.update(row.ref,{reminderMs:null});return validToken(token)?{token,start:r.startMs,patientUid:r.patientUid}:null;
    });
    if(job){
      try{await send({token:job.token,notification:{title:'AI Health Care',body:'You have an upcoming appointment. Check your appointment list.'},
        android:{ttl:Math.max(0,Math.min(3600000,job.start-now)),notification:{tag:row.id}},data:{screen:'donationAppointments'}});}
      catch(e){if(!['messaging/invalid-registration-token','messaging/registration-token-not-registered'].includes(e.code)){
        await db.runTransaction(async tx=>{const r=(await tx.get(row.ref)).data();if(r?.kind==='donation'&&r.state==='confirmed'&&r.patientUid===job.patientUid&&r.startMs===job.start&&r.startMs>Date.now()&&r.reminderMs==null)tx.update(row.ref,{reminderMs:now});});
        throw e;
      }}
    }
  }
}
async function purgeExpiredShares(db){
  const snap=await db.collection('safetySharesV1').where('expiresAt','<=',Timestamp.now()).limit(200).get();
  for(const row of snap.docs){
    await db.runTransaction(async tx=>{const s=await tx.get(row.ref);if(s.exists&&s.get('expiresAt').toMillis()<=Date.now())tx.delete(row.ref);});
  }
}
module.exports={deliverDue,purgeExpiredShares,schedule:db=>onSchedule({schedule:'every 5 minutes',region:'us-central1',maxInstances:1},()=>Promise.all([deliverDue(db),purgeExpiredShares(db)]))};
