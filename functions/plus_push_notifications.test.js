'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const {runInNewContext}=require('node:vm');
const source=readFileSync(require.resolve('./plus_push_notifications'),'utf8');
const now=1800000000000;
const uid='patient-1',org='hospital-1',token='synthetic_token_123456789';
const device={uid,token,enabled:true,expiresMs:now+1000};
const member={organizationId:org,active:true,role:'hospital',duty:'bedManager',accessUntilMs:now+1000};
function harness(initial=device,current=device,membership=member){
  const sent=[],mod={exports:{}};
  const wrap=(_,handler)=>handler;
  const modules={
    'firebase-functions/v2/https':{onCall:wrap,HttpsError:Error},
    'firebase-functions/v2/firestore':{onDocumentCreated:wrap,onDocumentUpdated:wrap},
    'firebase-admin/messaging':{getMessaging:()=>{throw new Error('No live FCM in tests');}},
    'node:crypto':require('node:crypto'),
    './plus_access_policy':{id:v=>typeof v==='string'&&v.length>0},
  };
  runInNewContext(source,{module:mod,require:name=>{assert.ok(Object.hasOwn(modules,name));return modules[name];},Date:{now:()=>now}});
  const rows={notificationDevicesV1:[{data:()=>initial,ref:{get:async()=>({data:()=>current})}}],masterProviderMembersV1:[{id:uid,data:()=>membership}]};
  const db={collection:name=>({where:()=>({limit:()=>({get:async()=>({docs:rows[name]})})})})};
  return {sent,handlers:mod.exports(db,()=>({send:async msg=>sent.push(msg)}))};
}
const malformed=[undefined,null,NaN,Infinity,String(now+1000),now+0.5,now,now-1,Number.MAX_SAFE_INTEGER+1];
test('initial device selection rejects malformed, expired or noninteger expiry',async()=>{
  for(const expiresMs of malformed){const h=harness({...device,expiresMs});await h.handlers.appointmentUpdatePushV1({params:{uid}});assert.equal(h.sent.length,0,String(expiresMs));}
});
test('ownership recheck fails closed when expiry changes or owner/consent changes',async()=>{
  for(const expiresMs of malformed){const h=harness(device,{...device,expiresMs});await h.handlers.appointmentUpdatePushV1({params:{uid}});assert.equal(h.sent.length,0,String(expiresMs));}
  for(const current of [undefined,null,{...device,uid:'other'},{...device,enabled:false}]){
    const h=harness(device,current===undefined?null:current);await h.handlers.appointmentUpdatePushV1({params:{uid}});assert.equal(h.sent.length,0);
  }
});
test('organization notification excludes malformed or expired member access',async()=>{
  for(const accessUntilMs of malformed){const h=harness(device,device,{...member,accessUntilMs});await h.handlers.bedRequestPushV1({data:{data:()=>({state:'requested',hospitalId:org})}});assert.equal(h.sent.length,0,String(accessUntilMs));}
  const h=harness(device,device,{...member,organizationId:'other'});await h.handlers.bedRequestPushV1({data:{data:()=>({state:'requested',hospitalId:org})}});assert.equal(h.sent.length,0);
});
test('eligible devices still receive only generic notification and valid staff receive updates',async()=>{
  const h=harness();await h.handlers.appointmentUpdatePushV1({params:{uid}});assert.equal(h.sent.length,1);assert.equal(h.sent[0].token,token);assert.equal(h.sent[0].notification.body,'Open the app to check your latest updates.');assert.equal(h.sent[0].data,undefined);
  await h.handlers.bedRequestPushV1({data:{data:()=>({state:'requested',hospitalId:org})}});assert.equal(h.sent.length,2);
});
