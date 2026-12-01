# Health education callable — deployment gate

Source only; this function has not been deployed to aihc-81ac1.
Confirm the existing project configuration, billing, approved Gemini model, provider data processing/retention terms and privacy notice before deployment. Do not use personal medical records in this service. Configure GEMINI_API_KEY in Secret Manager (never in the app, git or logs), and GEMINI_MODEL through Firebase parameter configuration. Verify that the model supports generateContent.

Review existing deployed Firestore rules and ensure internalAiQuotaV1 is inaccessible to all client SDKs; the server uses Admin SDK. Do not deploy the repository's draft rules over the existing project. Assess App Check and abuse controls before public rollout. The function requires an authenticated verified-email user, explicit per-question consent, per-user and global usage caps, and does not store prompts or answers in Firestore. Provider processing still occurs. AI output is unverified general education, not medical advice.

After approval, deploy only the named function, not all functions or Firestore rules:
firebase functions:secrets:set GEMINI_API_KEY --project aihc-81ac1
firebase deploy --only functions:health-education:healthEducationV1 --project aihc-81ac1

Verify deployment targeting with the current Firebase CLI before execution. Test with a non-sensitive general question on a verified test account; verify errors for unauthenticated requests, missing consent and quota limits. Do not advertise service availability until those checks pass.
