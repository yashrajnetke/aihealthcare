const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { validateQuestion, validModel, previousTurn } = require('./validation');
const { readProviderAnswer } = require('./provider_answer');
const { replyLanguage, quotaCount, educationMode } = require('./request_policy');
initializeApp();
const apiKey = defineSecret('GEMINI_API_KEY');
const model = defineString('GEMINI_MODEL');
const db = getFirestore();

exports.healthEducationV1 = onCall({
  region: 'us-central1', secrets: [apiKey], timeoutSeconds: 45,
  maxInstances: 2, concurrency: 10,
}, async (request) => {
  const uid = request?.auth?.uid;
  if (request?.auth?.token?.email_verified !== true || typeof uid !== 'string' ||
      uid.length < 1 || uid.length > 128 || /[\/\x00-\x1f\x7f]/.test(uid)) {
    throw new HttpsError('permission-denied', 'A verified email account is required.');
  }
  const question = validateQuestion(request.data);
  if (!question) throw new HttpsError('invalid-argument', 'Consent and a valid question are required.');
  const history = previousTurn(request.data);
  if (!history) throw new HttpsError('invalid-argument','Invalid previous exchange.');
  const language = replyLanguage(request.data.language);
  if (!language) throw new HttpsError('invalid-argument', 'Unsupported response language.');
  const mode = educationMode(request.data.mode);
  if (!mode) throw new HttpsError('invalid-argument', 'Unsupported education mode.');
  const chosen = model.value();
  if (!validModel(chosen)) throw new HttpsError('failed-precondition', 'AI model is not configured.');
  const now = new Date();
  const day = now.toISOString().slice(0, 10);
  const minute = Math.floor(now.getTime() / 60000);
  const quota = db.collection('internalAiQuotaV1');
  const userRef = quota.doc('user_' + uid);
  const globalRef = quota.doc('global');
  await db.runTransaction(async (tx) => {
    const [u,g] = await Promise.all([tx.get(userRef), tx.get(globalRef)]);
    const old = u.data() || {};
    const total = g.data() || {};
    let daily, perMinute, globalDaily;
    try {
      daily = quotaCount(old, 'daily', 'day', day);
      perMinute = quotaCount(old, 'perMinute', 'minute', minute);
      globalDaily = quotaCount(total, 'daily', 'day', day);
    } catch (_) {
      throw new HttpsError('unavailable', 'AI quota temporarily unavailable.');
    }
    if (daily >= 20 || perMinute >= 3 || globalDaily >= 200) {
      throw new HttpsError('resource-exhausted', 'AI usage limit reached. Try again later.');
    }
    tx.set(userRef, {day, minute, daily: daily + 1, perMinute: perMinute + 1});
    tx.set(globalRef, {day, daily: globalDaily + 1});
  });
  try {
    const res = await fetch('https://generativelanguage.googleapis.com/v1beta/models/' +
      encodeURIComponent(chosen) + ':generateContent', {
        method: 'POST',
        headers: {'content-type': 'application/json', 'x-goog-api-key': apiKey.value()},
        signal: AbortSignal.timeout(30000),
        body: JSON.stringify({
          systemInstruction: {parts: [{text: 'You provide general blood donation and health education only. Do not diagnose, prescribe, determine donor eligibility or blood compatibility, or replace professional care. For urgent or dangerous symptoms or urgent blood needs, advise contacting local emergency services or the treating hospital immediately. Never claim to have checked blood availability. Be concise, state uncertainty, and do not solicit identifying details. Reply in ' + language + '. Safety constraints apply in every language. ' + mode}]},
          contents: [...history,{role: 'user', parts: [{text: question}]}],
          generationConfig: {maxOutputTokens: 768, temperature: 0.2},
        }),
      });
    if (!res.ok) throw new Error('Provider unavailable');
    const answer = readProviderAnswer(await res.json());
    if (!answer) throw new Error('No complete answer');
    return {answer};
  } catch (_) {
    throw new HttpsError('unavailable', 'AI service could not return an answer. Consult a qualified clinician for medical questions.');
  }
});

Object.assign(exports, require('./appointments')(db));

Object.assign(exports, require('./hospital_resources')(db));

Object.assign(exports, require('./blood_coordination')(db));

Object.assign(exports, require('./private_care_planner').privateCarePlanner(db));
Object.assign(exports, require('./prescription_records').prescriptionFunctions(db));

Object.assign(exports, require('./community_blood').communityBlood(db).api);
exports.donationAppointmentRemindersV1=require('./donation_reminders').schedule(db);
// AIHC Plus scoped callables; release only after integration and security review.
Object.assign(exports, require('./master_provider')(db));
Object.assign(exports, require('./plus_doctor_registration')(db));

Object.assign(exports, require('./hospital_beds')(db));

Object.assign(exports, require('./directed_blood_requests')(db));

Object.assign(exports, require('./plus_doctor_schedule')(db));

Object.assign(exports, require('./appointment_communication')(db));

Object.assign(exports, require('./plus_clinical_records')(db));

Object.assign(exports, require('./plus_push_notifications')(db));
