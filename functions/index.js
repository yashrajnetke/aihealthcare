const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { validateQuestion, validModel } = require('./validation');
initializeApp();
const apiKey = defineSecret('GEMINI_API_KEY');
const model = defineString('GEMINI_MODEL');
const db = getFirestore();

exports.healthEducationV1 = onCall({
  region: 'us-central1', secrets: [apiKey], timeoutSeconds: 45,
  maxInstances: 2, concurrency: 10,
}, async (request) => {
  if (!request.auth || request.auth.token.email_verified !== true) {
    throw new HttpsError('permission-denied', 'A verified email account is required.');
  }
  const question = validateQuestion(request.data);
  if (!question) throw new HttpsError('invalid-argument', 'Consent and a valid question are required.');
  const chosen = model.value();
  if (!validModel(chosen)) throw new HttpsError('failed-precondition', 'AI model is not configured.');
  const now = new Date();
  const day = now.toISOString().slice(0, 10);
  const minute = Math.floor(now.getTime() / 60000);
  const quota = db.collection('internalAiQuotaV1');
  const userRef = quota.doc('user_' + request.auth.uid);
  const globalRef = quota.doc('global');
  await db.runTransaction(async (tx) => {
    const [u,g] = await Promise.all([tx.get(userRef), tx.get(globalRef)]);
    const old = u.data() || {};
    const total = g.data() || {};
    const daily = old.day === day ? old.daily : 0;
    const perMinute = old.minute === minute ? old.perMinute : 0;
    const globalDaily = total.day === day ? total.daily : 0;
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
          systemInstruction: {parts: [{text: 'You provide general blood donation and health education only. Do not diagnose, prescribe, determine donor eligibility or blood compatibility, or replace professional care. For urgent or dangerous symptoms or urgent blood needs, advise contacting local emergency services or the treating hospital immediately. Never claim to have checked blood availability. Be concise, state uncertainty, and do not solicit identifying details.'}]},
          contents: [{role: 'user', parts: [{text: question}]}],
          generationConfig: {maxOutputTokens: 768, temperature: 0.2},
        }),
      });
    if (!res.ok) throw new Error('Provider unavailable');
    const data = await res.json();
    const candidate = data.candidates?.[0];
    const answer = candidate?.content?.parts?.filter(p => !p.thought && typeof p.text === 'string').map(p => p.text).join('\n').trim();
    if (!answer || candidate.finishReason === 'SAFETY') throw new Error('No suitable answer');
    return {answer: answer.slice(0, 6000)};
  } catch (_) {
    throw new HttpsError('unavailable', 'AI service could not return an answer. Consult a qualified clinician for medical questions.');
  }
});
