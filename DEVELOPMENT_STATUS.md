# Production development status

## Verified 2026-11-30
- Firebase project aihc-81ac1; Android package com.diems.aih. Email authentication SDK, auth gate, sign out and build-time API key injection are wired.
- CI run [46460771935](https://github.com/yashrajnetke/aihealthcare/actions/runs/46460771935) succeeded at commit 8306996. Debug APK only; live authentication remains unverified and reported broken.
- Existing Firestore schema and deployed rules must be verified before writes. No production data changes authorized by this status update.
- Current home, donors, request, AI and profile screens remain incomplete; no live donor matching, alerts or AI verified.

## Official design
- [Figma design](https://www.figma.com/design/odk7YpOSj2OTSQFTp0A9nE)
- [Prototype](https://www.figma.com/proto/odk7YpOSj2OTSQFTp0A9nE/gdsc-2?node-id=1-2&starting-point-node-id=1%3A148)
- Verified design nodes: intro 1:148, splash 1:2 and 1:150, login 1:203, registration 1:175, emergency 759:540 and consent 759:549, language 762:541, guidance 762:587, smartwatch 767:597.
- Inspect each node's high-fidelity design context and assets before implementation. Do not embed whole screen screenshots or temporary asset URLs. Email OTP in design requires a real supported verification service; do not fake OTP. Sample smartwatch values must never be shown as real readings.

## Proposed milestones (December 2026)
- 1–4: design assets, onboarding, authentication and runtime verification.
- 4–7: profile, schema verification, home and navigation.
- 7–12: donor matching, emergency consent and notifications, maps.
- 12–14: Gemini and donation history.
- 14–17: smartwatch, languages and guidance.
- 17–20: security, device testing and release verification.
Dates are targets, not guarantees. Preserve existing backend and avoid duplicate work. Production release requires verified real functionality and security.

## Resume checkpoint — 2026-12-01
- Work checkpoint 793cc5d adds Android emulator launch and empty-login validation to CI. Result not yet verified.
- Commit 32361a1 removes raw authentication error codes from UI and unifies credential/account-status errors; configuration and network errors remain actionable.
- Commit a238829 adds regression tests for the error mapping. Tests and APK build await CI verification.
- No Firebase data, rules, credentials or deployed services were changed. Live authentication and physical-device validation remain open.

## Functional batch — 2026-12-01
- 06fc226: distinct registration and password reset screens, confirmation validation, Firebase SDK actions, navigation and password clearing.
- 31fe819: widget tests for registration validation and reset navigation.
- f3425b2: clear blood request group and form state after save; private share dialog is scoped to authenticated navigation.
- 0d1ab92: expanded APK emulator smoke test for the three auth screens; no live accounts created by the test.
- Figma login node 1:203 design context retrieved. Asset download failed (curl exit 6: could not resolve host www.figma.com); no design-fidelity claim. Flutter executable not available in local runtime; CI and device execution remain unverified.
- No Firebase production writes, rules changes, or alerts performed in this development session.

## Parallel functional batch — 2026-12-01
- Donation history: 6b3d6ff, c5f6f28, f1a2413 implement editing of self-reported records, source/date/field validation, transactional updates preserving unrelated fields, and regression tests. No live Firestore writes performed; deployed rules remain unverified.
- AI backend/client: 6342e4d, 28f9dfb, 22702b3, 5e8d771 implement English/Marathi/Hindi language selection, strict server allowlist, refreshed per-request consent, and fail-closed quota validation. Deployment and live Gemini calls remain pending. No server secrets changed.
- Donor discovery: 82d998d uses a server aggregate count instead of downloading individual donor records; existing city/group filters and query limit retained. Deployed permissions and runtime behavior require validation.
- CI: 0124b35 adds a separate backend validation job independent of Android compilation. Local Node 22 executed request_policy.test.js: 3 passed, 0 failed; both tested file Git blob hashes match repository versions. Flutter, emulator, latest APK and live backend tests remain unverified. No latest workflow run returned by the available commit-workflow lookup (PR-triggered runs only).
- Original uploaded README recovered; core scope is blood donation, emergency alerts, live map, health tracker, AI guidance. Doctor/appointment expansion requires authenticated provider data and authorization design; do not represent private appointment drafts as actual bookings. Figma asset/render verification remains blocked. Next: verify latest CI, deployed schema/rules and Firebase login, enable real consent-controlled notifications and health tracker, and complete original design.
