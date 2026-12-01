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

## Health tracker and doctor discovery batch — 2026-12-01
- Health tracker: 9fbfa54, 867c6fe, bb5699f, f4cb462, f6d22a0, 44285a6 add read-only Android Health Connect steps and latest heart-rate reads, explicit per-read consent, source/timestamp display, error and empty states, dashboard access and generated Android privacy rationale activity. Data stays in memory; no direct wearable pairing, uploads, or medical monitoring. Requires compatible Health Connect source and physical-device verification. Android minimum SDK is 26; Flutter health pinned to 13.2.0, which requires Dart 3.8+. Native/plugin build compatibility remains unverified.
- Doctor discovery: 8adf51a, ecb4f10, db0aff5 provide user-selected specialty and locality search via real Google Maps URL, failure recovery, privacy notice, dashboard navigation and URL-validation tests. Not a verified provider registry, doctor dashboard or appointment booking system.
- Tests/CI: 3b82c64 and 4783205 add Android configuration regression test and independent CI execution. Local Python 3.13.5 executed one test successfully (1 passed, 0 failed); local copies of script/test matched repository Git blob hashes 1ff0eeea98d3760ed36f68474913e20a376955cc and 8be044de677b741c4baab89f56c28db50c4f2e74. Flutter tests and device testing not run locally: Flutter/Dart absent, direct GitHub checkout fails DNS resolution. CI status pending verification; no new APK claimed.
- Reference: https://pub.dev/packages/health/versions/13.2.0 and Android Health Connect setup documentation. No Firebase production changes. Next: verify Android build, Health Connect permission/data flow on a physical phone, live authentication, deployed rules, then remaining notifications and original UI.

## CI failure repair — 2026-12-01
- Confirmed Android CI [46654257152](https://github.com/yashrajnetke/aihealthcare/actions/runs/46654257152) at d5dfc42: dependency resolution and Flutter analysis passed; 19 Flutter tests passed, 3 failed. Backend tests 8/8 and Python manifest test 1/1 passed. APK build, artifact upload and emulator job skipped.
- fad9f6a: corrected dashboard scroll/tap test and registration test to use the actual dedicated registration page and its submission button. Assertions retained.
- 379f2df, 4a09a3b, eb6d83d, f7428a9: bounded external Maps launch to 10 seconds, injected a launcher for widget tests only (real platform launcher remains the production default), covered failure, exception, success and timeout recovery.
- Post-fix CI runs observed in progress, not yet verified. See branch Actions runs; use the repository Actions runs endpoint to retrieve push workflows, not just commit-associated PR workflows. No test bypasses, production Firebase changes or new verified APK.

## Google authentication — 2026-12-01
- c690293, 3e31470: Google Sign-In SDK dependency, real Google ID-token exchange via Firebase Auth, Google cancellation, and dual-session sign-out. Existing email/password methods preserved. Public web OAuth client ID verified against the uploaded google-services-1.json for project aihc-81ac1 and package com.diems.aih; no service-account key or OAuth client secret added.
- e0e4459, 76cad16: functional Continue with Google action on login and registration screens; Firebase auth stream alone grants dashboard access. Handles cancellation, provider disabled, account conflict and token rejection.
- afd0805: five isolated widget tests covering action/cancel/retry, provider disabled, credential conflict, pending-request controls and screen availability; these do not prove real Google login.
- 531eb99: CI reports actual APK signing certificate and optionally restores owner-supplied persistent debug signing key from ANDROID_DEBUG_KEYSTORE_BASE64 (standard Android debug alias/password); this secret has not been configured or verified by this session. Google provider must be enabled and actual APK SHA-1 registered in Firebase; Google account sign-in requires user/device interaction. No changes made to Firebase users, deployed rules or provider settings. Latest CI and physical-device login not yet verified.

## Device-local reminders — 2026-12-01
- Added optional device-local health reminder using flutter_local_notifications 19.5.0, actual Android scheduling, generic lock-screen text, permission request, pending schedule verification, cancellation and dashboard integration. One reminder per installation, no medical details or Firebase writes, approximate delivery, explicitly persists after sign-out. It is not an emergency alert, medicine adherence guarantee or appointment booking. Added Gradle desugaring, boot receiver and notification icon configuration plus Python and Flutter tests. Device notification delivery and CI remain unverified at commit time.
- Verified Google-enabled CI run 46657088782 reached successful Flutter analysis and test suite, backend job success; APK was still compiling. Live Google account sign-in remains unverified.

## Build verification and emulator regression — 2026-12-01
- Google-enabled commit 16c0956, CI run [46657088782](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657088782): Flutter analysis and 30 Flutter tests passed; backend job passed, APK compiled, artifact upload and signing certificate verification passed. Debug APK ZIP [artifact 15493451296](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657088782/artifacts/15493451296), before device-local reminder changes. Emulator job still running at inspection; real Google account login not verified.
- Earlier run 46655762357 successfully built its APK but emulator smoke test failed locating Confirm password. Commit 88c0c38 adds bounded scroll-aware accessibility label search, diagnostic labels and checks for real registration/Google controls. Does not bypass registration or claim Google account login. Retest pending.
- Reminder commit 7961c0f: CI run 46658050992 Android configuration and backend tests passed, Flutter analysis passed; Flutter tests and native APK build awaiting results. No production Firebase data/rule changes or external notifications sent.

## Shared location entry — 2026-12-01
- Added reusable location entry to profile, donor search and registration, blood request city, blood bank/hospital and doctor discovery. Local country/city dataset search, prefix suggestions, optional device current-location lookup with foreground permission and reverse geocoding, manual fallback. Country selection filters city suggestions; country-wide query permitted for external Maps only. Facility names remain manual (a GPS city cannot identify a hospital). No schema change or continuous location tracking; no raw coordinates persisted. Updated Android permissions and regression tests. CI and physical GPS verification pending.

## Account and profile autofill — 2026-12-01
- Profile: optional Autofill my details fills blank name from authenticated Firebase display name, displays available account email/phone without copying to Firestore, and offers explicit one-time location lookup for missing city. Android keyboard name autofill hint. Existing nonblank values preserved. Blood group requires user entry/review.
- Donor registration: Use saved profile reads own existing document with session guard, fills blank city and previously self-reported blood group, clears publication consent. Blood request: Use my saved city fills only missing city and clears save consent; user must verify hospital city; never infer patient blood group or units. No contact scraping, background collection, automatic submissions or new database fields. Added validation tests; CI and live runtime verification pending.

## Profile document import — 2026-12-01
- Explicit user-selected JPG/PNG or PDF (15 MB, up to 3 pages) with on-device Latin-script ML Kit OCR. Bounded PDF rendering, cleanup of generated images and picker cache, conservative extraction of explicitly labelled name and city, editable review before filling only blank profile fields. No identity numbers, raw OCR, images, medical group or other document fields sent to Firebase; existing save unchanged. No identity verification claim. Added parser tests; OCR and native builds require verification.
- Prior CI 46666725236: 30 Flutter passed, 5 Maps widget tests failed (city-loading spinner prevented settling). Introduced bounded city loading with nonanimated status and test-only injected city loader; existing production dataset retained and Maps assertions preserved. Retest pending.

## Nearby facility map — 2026-12-01
- In-app OpenStreetMap map via flutter_map and bounded live Overpass hospital/blood bank query within approximately 5 km. Explicit location consent, foreground GPS permission, coordinates rounded to 0.01 degrees before query, no Firebase location writes, filtered markers/list, straight-line distances, Google directions, attribution and manual city search fallback. Public map/data services are best effort and not verified for emergency availability; production scale requires suitable service capacity. Added validation tests; CI, device GPS, live query and map rendering remain unverified at commit time.

## Signing enforcement and AI education modes — 2026-12-01
- Map commit 1c92d32, CI 46667958281: 41 Flutter tests passed, backend and APK build passed; emulator failed to locate Confirm password. Commit 1893831 adds explicit accessibility label; retest pending at this checkpoint. Map/live GPS and Google account sign-in not device-verified.
- User screenshot shows registered permanent SHA-1 and SHA-256 for com.diems.aih. CI now requires ANDROID_DEBUG_KEYSTORE_BASE64 and refuses artifact publication unless APK certificate matches both registered fingerprints. No temporary key fallback. Added independent Python signing-policy tests. Actual secret availability and signed APK must be confirmed by CI; production Firebase settings unchanged. Google cancellation message now distinguishes incomplete sign-in from confirmed user cancellation.
- Added five selectable AI education topics (general, symptoms, report terminology, prevention, specialties) with explicit per-request consent reset, fixed server-side mode allowlist and safety guidance, backward-compatible general default. Existing Gemini callable used; deployed function not verified, no diagnosis or report upload. Added Node mode-validation test. Next: inspect latest CI/signature, verify real Google login on physical device, deploy AI backend only with authorized configuration; doctor registry, bookings and record access still pending live schema/authorization.

## Emergency assistance and facility contacts — 2026-12-01
- Added emergency assistance screen with explicit confirmation before opening India's 112 dialer; official source https://www.mha.gov.in/emergency-response-support-system-erss. No automatic calls, no ambulance dispatch claim, outside-India guidance and existing facility navigation. Added widget and URI tests that never dial actual emergency services.
- Nearby map now exposes listed addresses and validated telephone numbers when present in real OSM data, explicit dialer confirmation, no fabricated contact information. Added parser tests. Tests/build/device verification pending.

## Facility regression repair and private visit history — 2026-12-01
- CI 46674243605 failed Flutter analysis with corrupted nearby facility parser after contact feature patch. Rebuilt parser from previously verified 1c92d32 source, retaining bounded phone/address validation and single service definition (aebbdfd). Backend signing tests passed; retest required.
- Added self-reported hospital visit history screen with actual owner-scoped Firestore create/list/update/delete, explicit consent, bounded fields/date checks, server-confirmed listing, transaction checks and draft owner-only rules for new visitHistoryV1 subcollection. No diagnosis, prescription, official record or booking claim. Rule changes are repository-only; deployed access must be checked and safely merged by authorized owner before live use. Added date/text tests; Flutter/Firestore rule emulator and device testing not yet verified.

## Permanent certificate confirmed; emergency widget repair — 2026-12-01
- Run 46672971117, commit 1893831: actual APK build and upload succeeded, 41 Flutter tests passed. apksigner logs confirm SHA-1 63693f8ad10e2c4d2cae42cde75e1ca998b6b8a8 and SHA-256 815b5551809d64e1495cf306e1c402185c8c132a9cee2340b21011e1ccfa2297 match the user's Firebase screenshot. Artifact https://github.com/yashrajnetke/aihealthcare/actions/runs/46672971117/artifacts/15502891993. Emulator job running at inspection. Live Google account login not verified. This APK predates AI mode, facility contacts, emergency dialer and visit history changes.
- Run 46674532658: repaired facility parser passed analysis; 44 Flutter tests passed and one failed (emergency confirmation test pumpAndSettle timed out due to continuously animated progress behind dialog). Replace animation with static waiting status, preserving busy lock, confirmation and existing assertions. Latest CI retest pending.

## Appointment workflow — 2026-12-01
- Implemented server-controlled appointment slot discovery, verified-user requests, transactional single-slot reservation, bounded request quota, own request lists, authorized provider confirmation/decline and patient cancellation. Patient and provider UI routes integrated; real callable functions, no dummy clinics or appointments. Administrator-managed registry/slot contract in functions/APPOINTMENTS.md. New collections remain server-only under repository default deny; verify deployed rules before use. No backend deployment or provider provisioning performed. Added pure policy tests; transaction concurrency and live Firebase integration still need emulator/production verification. Provider contact coordination and notifications remain pending.

## Stabilization gate — 2026-12-01
- Runs #110 (46674956337) and #111 (46675553298): each passed all 47 Flutter tests, backend tests, APK build, permanent signature verification and artifact upload. Both failed Android device-smoke at exact Confirm password accessibility label; actual Google sign-in not verified. Latest verified compiled APK (not fully tested release) is e761bb5 artifact 15504150172, https://github.com/yashrajnetke/aihealthcare/actions/runs/46675553298/artifacts/15504150172.
- Replace merged confirmation semantics with independent visible text label and keyed password field, preserve matching-password validation. Add small-screen mismatched-password regression and exercise missing credentials on Android registration before checking Google control. Collect screenshot/XML on fresh signed-out emulator failure; diagnostic artifacts contain no live user accounts. Ignore checkpoint-only pushes in Android CI. No new production features or Firebase changes in this batch. Next: require green Flutter + backend + permanent signature + device smoke; inspect new diagnostic artifact on failure. Physical Google login and deployed callable/rule integration remain external verification gates.

- Run #112 (46678358824) failed analyzer at auth_gate.dart:231 because Semantics has a non-const constructor. Removed invalid const, retained independent visible label and constant Text child. Hardened small-screen regression to scroll to lazily built confirmation and mismatch message. Backend tests passed; retest pending. No new feature expansion until stabilization.

## Appointment withdrawal and AI response safety — 2026-12-01
- Added assigned active-provider withdrawal of a confirmed future appointment with transactional withdrawal of its slot, patient-visible cancellation state, explicit confirmation and policy regression test. Withdrawn slots are not automatically reopened. Clinic-approved contact remains required; no notification is sent.
- AI provider parser rejects mixed unsupported tool/action/media payloads and malformed candidate containers instead of showing partial health advice; added regression coverage.
- Repository-only changes. No Firebase data, deployed rules, provider records or secrets changed. CI, live deployment and device verification pending; no new verified APK claimed.

- Verification for e357fa28649f5435366bc5d38a305f27a162040e: Node.js 22.16.0 ran appointment_policy.test.js and provider_answer.test.js locally, 7 passed, 0 failed. All four tested source/test blob hashes matched GitHub. This does not verify callable transactions, Flutter UI, deployed AI, or APK compilation. Next: inspect Android CI and verify callable deployment with authorized emulator/provider configuration.

## Isolated parallel workstreams — 2026-12-01
- Appointment inbox branch `feature/appointment-inbox-v1` at d2ca84c29b1e2b8c796bb2ded7af5164aed1dc1e: transactional patient/provider appointment status events, verified-account owner-scoped callable listing and mark-read, private dashboard inbox, strict public projection, Node and Flutter regression tests. Independent CI [46679737628](https://github.com/yashrajnetke/aihealthcare/actions/runs/46679737628) in progress. No push delivery or backend deployment; requires deployed-rule review and emulator transaction/authorization tests. No production appointment data created.
- Appearance branch `feature/app-preferences-v1` at 80f428d2adcc905b5de48915f0e41f7cd1569088: system/light/dark device-local preference persistence, accessible account settings, loading and save failure handling, controller regression tests. Independent CI [46679746349](https://github.com/yashrajnetke/aihealthcare/actions/runs/46679746349) in progress. This is functional appearance control, not a claim of original Figma visual fidelity.
- Both branches advanced concurrently using independent GitHub calls; branch validation uses no production secrets or deployment. Review latest CI, reconcile any newer main-branch changes (both touch main.dart), then integrate one at a time and run full Android signed build/emulator smoke. Do not recreate these modules. Main branch Android run 46679202164 at e357fa2 was in progress; backend run 46679202205 passed. No new APK or complete release claimed from this batch.

- Concurrent withdrawal change reconciled in the appointment inbox branch: b70800e97d65de9c371719ce229f1e8d6dc7efce preserves the latest provider-canceled transition and withdrawn slot state, produces a distinct private notice and adds a regression test. Latest branch validation supersedes initial d2ca84c. Latest observed workflow states: [{"branch":"feature/initial-flutter-app","runs":[{"id":46679202164,"status":"in_progress","conclusion":null,"sha":"e357fa28649f5435366bc5d38a305f27a162040e","name":"Android integration"},{"id":46679202205,"status":"completed","conclusion":"success","sha":"e357fa28649f5435366bc5d38a305f27a162040e","name":"Health education backend checks"}]},{"branch":"feature/appointment-inbox-v1","runs":[{"id":46680006888,"status":"in_progress","conclusion":null,"sha":"b70800e97d65de9c371719ce229f1e8d6dc7efce","name":"Independent feature validation"},{"id":46679994890,"status":"completed","conclusion":"cancelled","sha":"463b509be6c30551d74975e3347369a27ffa6cbb","name":"Independent feature validation"}]},{"branch":"feature/app-preferences-v1","runs":[{"id":46679746349,"status":"in_progress","conclusion":null,"sha":"80f428d2adcc905b5de48915f0e41f7cd1569088","name":"Independent feature validation"}]}]. Resume from these commits; merge only after review and successful checks. Existing hourly automation updated to resume both workstreams and the expanded scope. No production deployments.

## AI provider response hardening — 2026-12-01
- Reject unsupported tool, file, media or code payloads even if marked as internal thought; reject nonboolean thought flags and array parts. Continue omitting genuine thought text. Node 22.16.0 local syntax check and provider_answer.test.js: 5 passed, 0 failed. No live Gemini calls, Firebase changes or deployment. Keep existing independent workstreams; appearance branch CI passed, appointment inbox backend passed with Flutter pending at inspection. Main signed APK compilation still running at inspection. Review and integrate after CI, then verify real Firebase and device behavior.
