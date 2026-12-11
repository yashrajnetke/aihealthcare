'use strict';
// Pure validation; no diagnosis, dose calculation or prescribing.
function reservedDocumentId(value){return value.startsWith("__")&&value.endsWith("__")}

function normalizeId(value){return typeof value==="string"&&/^[A-Za-z0-9_-]{20,80}$/.test(value)&&!reservedDocumentId(value)?value:null}

function ownerUid(req){const uid=req?.auth?.uid;return req?.auth?.token?.email_verified===true&&typeof uid==="string"&&uid.length>=1&&uid.length<=128&&!/[/\u0000-\u001f\u007f-\u009f]/.test(uid)&&uid!=="."&&uid!==".."&&!reservedDocumentId(uid)?uid:null}

function exactKeys(value,keys){return !!value&&typeof value==="object"&&!Array.isArray(value)&&Object.keys(value).length===keys.length&&keys.every(k=>Object.hasOwn(value,k))}

function boundedText(value,max,optional=false){if(typeof value!=="string"||value.length>max||/[\u0000-\u0008\u000b-\u001f\u007f]/.test(value))return null;const s=value.trim();return s||optional?s:null}

function validDate(value,now){if(typeof value!=="string"||!/^\d{4}-\d{2}-\d{2}$/.test(value)||value<"1900-01-01"||!Number.isSafeInteger(now)||now<0||now>8640000000000000-86400000)return false;const date=new Date(value+"T00:00:00.000Z");return Number.isFinite(date.getTime())&&date.toISOString().slice(0,10)===value&&date.getTime()<=Math.floor((now+86400000)/86400000)*86400000}

function normalizeCreate(data,now){if(!exactKeys(data,["requestId","title","instructions","prescribedOn","consent"])||data.consent!==true)return null;const requestId=normalizeId(data.requestId),title=boundedText(data.title,120),instructions=boundedText(data.instructions,500,true);if(!requestId||!title||instructions===null||!validDate(data.prescribedOn,now))return null;return {requestId,title,instructions,prescribedOn:data.prescribedOn}}

function normalizeDelete(data){return exactKeys(data,["id","confirmed"])&&data.confirmed===true?normalizeId(data.id):null}

function publicRecord(id,record,now){if(!record||record.source!=="self-reported"||!Number.isSafeInteger(record.createdAtMs)||record.createdAtMs<0||record.createdAtMs>now+60000)return null;const normalized=normalizeCreate({requestId:id,title:record.title,instructions:record.instructions,prescribedOn:record.prescribedOn,consent:true},now);return normalized?{id,title:normalized.title,instructions:normalized.instructions,prescribedOn:normalized.prescribedOn,createdAtMs:record.createdAtMs,source:"self-reported"}:null}

function sameRecord(existing,record){return !!existing&&existing.source==="self-reported"&&existing.title===record.title&&existing.instructions===record.instructions&&existing.prescribedOn===record.prescribedOn}

module.exports = {normalizeId, ownerUid, exactKeys, normalizeCreate, normalizeDelete, publicRecord, sameRecord};
