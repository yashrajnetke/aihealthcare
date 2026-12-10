# AI Health Care

Flutter Android application for blood donation assistance, personal health tools and general AI health education. **Development build — not a production-verified medical service.**

| Project configuration | Value |
|---|---|
| Application ID | `com.diems.aih` |
| Firebase project | `aihc-81ac1` |
| Framework | Flutter / Dart |
| Development branch | `feature/initial-flutter-app` |
| Current package version | `0.1.0+1` (multiple builds share this version; identify builds by commit/run, not version alone) |
| UI reference | [Original Figma design](https://www.figma.com/design/odk7YpOSj2OTSQFTp0A9nE) |

## Verified patient and Plus debug APKs (7 December 2026)

| App | Download | What passed |
|---|---|---|
| AI Health Care (patient) | [Debug APK ZIP](https://github.com/yashrajnetke/aihealthcare/actions/runs/47844298754/artifacts/16071346993) | [Android integration](https://github.com/yashrajnetke/aihealthcare/actions/runs/47844298754): Flutter analysis/tests, backend tests, development signing, install and signed-out login-screen smoke on Android emulator |
| AI Health Care Plus (staff) | [Firebase-configured debug APK ZIP](https://github.com/yashrajnetke/aihealthcare/actions/runs/47842962118/artifacts/16070501339) | [Plus CI](https://github.com/yashrajnetke/aihealthcare/actions/runs/47842962118): Flutter analysis/tests, configured build, provider and synthetic-data checks in isolated Firestore; no signed-in Android smoke test |

[PR #52](https://github.com/yashrajnetke/aihealthcare/pull/52) integrated both app entry points and the shared workflows. Patient APK source: `b5a906a`. Staff APK source: `2bcbfc3`, with [no file differences](https://github.com/yashrajnetke/aihealthcare/compare/2bcbfc36c10c7858612e420ff8df1c9c063f381a...b5a906ab51a8d055333e017a67974a8c87d470e7) from the patient build source. The separate offline staff demo cannot receive patient requests. The links above are standard development builds, not staging builds or a production release.

Sign into GitHub if prompted, extract the downloaded ZIP and install the included APK. Do not uninstall an existing app with unsynced data just to bypass a signing conflict.

| Workflow | Verified in isolated tests | Still to verify on devices |
|---|---|---|
| Patient to verified blood bank | Request mapping, bank-specific access, deduplication and acknowledgement returning to patient | Sign into both apps; use **Write to a verified blood bank** and measure when the request first appears. Directed requests do not carry the community urgency field. |
| Patient to hospital for a bed | Assigned queue, bed confirmation and admission status returning to patient | Confirm real-device request/response transport and timing with synthetic accounts in staging. |
| Doctor schedule and booking | Published slots, appointment status and consent-bound communication | Doctor TOTP and authenticated app-to-app workflow. |
| Clinical reports and prescriptions | Authorized clinician entry and patient-consent controls for appointment-linked records | Authenticated device flow; broader attachment workflow and production permissions are separate. |
| Community donor requests and private features | [Seven isolated Firebase emulator jobs](https://github.com/yashrajnetke/aihealthcare/actions/runs/47844298682), including community blood, care planning, appointments and prescription records | Live phone OTP, FCM receipt, donor/location behavior, backend deployment and web hosting. |

Plus checks the visible foreground queue every five seconds in normal conditions. This is not a measured response time. Use the [isolated staging runbook](master_app/STAGING_PAIR.md) for device acceptance and [report comparison](coordination/REPORT_IMPLEMENTATION.md) for broader feature implementation notes.

## Historical feature audit (1 December 2026)

The tables and earlier build references below are retained as a historical snapshot. Use the verified pair and status above for current evidence.

Source audit revision: [`86e6698`](https://github.com/yashrajnetke/aihealthcare/commit/86e66987d140d50a027585439eb89be451520715). Git comparison against the verified APK revision showed only three coordination JSON changes, no app code changes. Open feature PRs are **not** included simply because their code exists in a separate branch.

See the [current Firebase connection audit](coordination/FIREBASE_CONNECTION_AUDIT.md) for the device-local, Firestore and server-backed feature breakdown.

### Historical feature status and verification matrix

**Legend:** Implemented = code integrated in reviewed source; Automated = relevant automated tests exist and/or previously observed checks passed; Emulator = scoped isolated emulator test passed; Pending = incomplete or not integrated; Live unverified = deployed services/device behavior not confirmed. A successful aggregate workflow is not proof of every UI action or external service. No feature is declared production-ready merely from this audit.

| Feature | Current implementation / evidence | Remaining verification or limitation |
|---|---|---|
| App startup and dashboard | Implemented auth-gated Material 3 dashboard, five-tab navigation, lazy screen creation and navigation tests | Original Figma fidelity unverified; complete splash/onboarding pending |
| Email/password login | Firebase SDK integration, error privacy and signed-out emulator UI checks | Actual live account login not verified |
| Registration | Separate registration screen, confirmation and field validation; widget and signed-out smoke tests | Real account creation and backend authorization unverified |
| Password recovery | Real Firebase reset action and navigation; UI tests | Actual reset email delivery unverified |
| Google login | Google SDK/Firebase credential exchange, cancellation and error handling; widget checks, registered signing certificate policy | Provider enabled status, Google account/device flow unverified |
| Email verification | Verification and token recovery integrated via PR #5; branch and combined Flutter checks passed | Real verified account/token refresh unverified |
| Logout and session isolation | Firebase/Google sign-out and guarded navigation; session navigation tests | Physical-device cross-account check needed |
| Patient profile | Owner-scoped profile editing and optional autofill | Live schema, deployed owner permissions, device validation |
| Profile document import | User-selected image/PDF, on-device text recognition, bounded page processing and review before autofill | Real OCR accuracy and PDF device behavior unverified; PR #8 label rejection pending |
| Donor registration | Availability and consent controls, owner records | Live Firestore authorization and actual donor publication unverified |
| Donor search | City/blood-group filtered aggregate count | No confirmed individual matching, contact or blood availability; deployed permission checks |
| Blood request | Private request draft, save and explicit share details | Not live blood dispatch; actual notification/donor coordination pending |
| Donation history | Self-reported records with editing/validation and transaction logic | Production rules and live CRUD unverified |
| Blood banks/hospitals | External Maps search and nearby map navigation; URL and facility parsing tests | Live facility accuracy/availability and device GPS unverified |
| Nearby map and facility contacts | OpenStreetMap/Overpass query, consent, rounded location, listed phone/address and dialer confirmation | Public service reliability, real query, device rendering and GPS unverified; no guaranteed emergency supply |
| Shared location field | Country/city suggestions, foreground location permission and reverse geocoding, manual fallback | Physical GPS and dataset coverage unverified |
| AI health assistant | Flutter client and real Gemini callable source; auth/consent/quota and response parsing | Deployment, secret/model configuration and real Gemini call unverified |
| Symptom information | General education mode with urgent-care guidance | Not diagnostic assessment or validated clinical triage |
| Report terminology | General educational explanation mode | No personalized clinical report interpretation or medical diagnosis |
| Preventive health | General education mode | Not individualized medical recommendations |
| Doctor specialty guidance | AI specialty education mode | Not a verified clinician referral |
| AI language selection | English, Marathi and Hindi response mode | Real multilingual model quality unverified |
| AI privacy and validation | Existing consent per question, bounded inputs, safety parsing and quota policy | PRs #3, #6, #9, #11 pending; no automatic PII redaction guarantee; provider processing applies |
| Doctor finder | User-selected specialty and locality opens Maps; widget checks | Not a verified doctor directory, clinic availability or booking system |
| Patient appointments | Patient request/cancel, available provider slots, verified-account callables and transaction constraints | Requires approved provider registry and deployed functions; actual bookings unverified |
| Provider appointments | Provider-authorized confirmation/decline/withdrawal, basic provider view | Not full doctor dashboard, credential verification or clinical record access |
| Appointment inbox | Owner-scoped transactional status notices, refresh and mark-read, integrated | Not push notifications; live deployment unverified |
| Appointment race prevention | Firebase emulator tested rules and actual callable transaction handlers in isolated project | PRs #1/#2 retry and consistency hardening pending; no live HTTP callable/auth transport test |
| Hospital visit history | Self-reported visit CRUD and owner-only repository rules; validation tests | Live rules and authenticated CRUD unverified; not certified medical records |
| Prescription records | Backend-only draft PR #12 with owner-scoped policy and record code | Not merged or exported; Flutter UI, actual CI/emulator tests, deployment and provider workflow pending |
| Official medical reports / attachments | Profile import and self-reported history are distinct implemented tools | Secure clinical report storage, provider sharing and verified prescription issuance not complete |
| Health reminders | Device-local scheduled notification, permission, cancel and verification of pending schedule | Actual notification delivery/device reboot behavior unverified; no medication adherence guarantee |
| Push notifications | Private refresh-based inbox and local reminders exist | Real FCM/push delivery, emergency alerts and provider contact coordination pending |
| Health tracker | Read-only Android Health Connect steps/latest heart rate, explicit consent | Device data availability and permissions unverified; no direct wearable pairing or clinical monitoring |
| Emergency assistance | Confirmed opening of India's 112 dialer, hospital finder and tests that do not dial real emergency numbers | No ambulance dispatch, emergency response or hospital availability guarantee |
| App guidance | English/Marathi/Hindi guide and navigation tests | Complete localization of every screen and original onboarding pending |
| Appearance/settings | System/light/dark device-local preference, integrated with tests | Full accessibility audit and design fidelity pending |
| Security / Firebase rules | Owner-scoped repository rules, server-only appointment/quota paths, verified-email checks; isolated rule tests passed | Live deployed rules, IAM, App Check, privacy/retention review and comprehensive security audit pending |
| APK and CI | Debug build and signed-out smoke verified at run #134 | Production signing/release, full logged-in end-to-end testing, APK size profiling pending |

## APK size audit — are features missing?

The audit listed all 151 returned development-branch workflow runs in the snapshot (128 named **Android integration**, 23 other workflows). Every one of the 128 Android runs had its artifact listing checked. There were **57 successful, 65 failed and 6 running** at the time of the workflow snapshot. **81 APK ZIP artifacts** were found and listed as unexpired: 57 from successful runs, 21 from failed workflows, 3 from running workflows. The other 47 runs returned no APK archive at inspection. Later runs, completion state and retention can change these counts. A failed workflow may still have compiled an APK; it is not recommended if later tests failed. Old successful workflow criteria differed; only the latest run was checked for all current job gates.

| Milestone | APK ZIP size (MB, decimal) | Interpretation |
|---|---:|---|
| [Run #14](https://github.com/yashrajnetke/aihealthcare/actions/runs/46460771935) / 8306996 | 74.902 | Early development |
| [Run #97](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657088782) / 16c0956 | 81.710 | Compiled, later smoke failed |
| [Run #105](https://github.com/yashrajnetke/aihealthcare/actions/runs/46672971117) / 1893831 | 106.925 | Compiled and signing verified, smoke failed |
| [Run #111](https://github.com/yashrajnetke/aihealthcare/actions/runs/46675553298) / e761bb5 | 106.960 | Compiled, smoke failed |
| [Run #114](https://github.com/yashrajnetke/aihealthcare/actions/runs/46679202164) / e357fa2 | 106.959 | Successful workflow |
| [Run #116](https://github.com/yashrajnetke/aihealthcare/actions/runs/46680514354) / 1df8ff1 | 108.429 | Appearance and appointment inbox integrated; smoke passed |
| [Run #134](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684712048) / 8adbee9 | 108.431 | Latest fully successful workflow at audit |

- Measured archive range: 74.898–108.431 MB. ZIP sizes grew overall; there is no evidence of a 120+ MB **ZIP** in the audited history.
- The user previously reported an APK over 120 MB. The actual APK binary and installed size are not equivalent to ZIP metadata. The reported earlier 120+ MB file was not identified or independently measured here.
- [Compare early source to verified APK](https://github.com/yashrajnetke/aihealthcare/compare/8306996...8adbee9): no deleted Dart source files in the returned comparison; 22 new Dart module files, existing authentication/backend/main updated, and dependency additions. [Compare combined appearance/inbox APK to latest verified APK](https://github.com/yashrajnetke/aihealthcare/compare/1df8ff1...8adbee9): account-verification recovery, emulator tests and coordination changes; no removed Dart modules. This supports feature expansion, not a proven binary-level equivalence of every version.
- The complete archive inventory below is based on GitHub metadata, not extraction, decompilation or installation of 81 APKs. A raw APK/ABI/resource comparison requires the original binaries and Android tooling. Equal ZIP size does not prove identical bytes or features.
- Current pipeline builds `flutter build apk --debug` (not an optimized release or split-ABI build). No size optimization or feature removal was performed as part of this README audit.

<details>
<summary>Full checked APK archive inventory (81 artifacts)</summary>

All sizes refer to compressed ZIP artifacts. Workflow result is the run's snapshot status, not a claim of full feature coverage.

| Android run # | Commit | Workflow | Download artifact ID | ZIP MB |
|---:|---|---|---|---:|
| 137 | `afef3b9` | [In progress](https://github.com/yashrajnetke/aihealthcare/actions/runs/46685814644) | [15508502568](https://github.com/yashrajnetke/aihealthcare/actions/runs/46685814644/artifacts/15508502568) | 108.431 |
| 136 | `684f128` | [In progress](https://github.com/yashrajnetke/aihealthcare/actions/runs/46685742184) | [15510101021](https://github.com/yashrajnetke/aihealthcare/actions/runs/46685742184/artifacts/15510101021) | 108.431 |
| 135 | `9d403e9` | [In progress](https://github.com/yashrajnetke/aihealthcare/actions/runs/46685648598) | [15510501655](https://github.com/yashrajnetke/aihealthcare/actions/runs/46685648598/artifacts/15510501655) | 108.431 |
| 134 | `8adbee9` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684712048) | [15510640360](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684712048/artifacts/15510640360) | 108.431 |
| 133 | `60f3438` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684421355) | [15507463681](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684421355/artifacts/15507463681) | 108.431 |
| 132 | `4e580d7` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684327056) | [15507128692](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684327056/artifacts/15507128692) | 108.431 |
| 131 | `cb07383` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684096999) | [15506632623](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684096999/artifacts/15506632623) | 108.431 |
| 130 | `a464429` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684030220) | [15508157948](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684030220/artifacts/15508157948) | 108.431 |
| 129 | `0df0938` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683897268) | [15509405326](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683897268/artifacts/15509405326) | 108.431 |
| 128 | `bedea49` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683414652) | [15508526074](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683414652/artifacts/15508526074) | 108.431 |
| 126 | `167a828` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683341296) | [15506367049](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683341296/artifacts/15506367049) | 108.431 |
| 125 | `fdfaa2b` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683285713) | [15508610927](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683285713/artifacts/15508610927) | 108.431 |
| 124 | `de98b72` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683253131) | [15506112225](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683253131/artifacts/15506112225) | 108.431 |
| 123 | `5ce8637` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683207929) | [15507367744](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683207929/artifacts/15507367744) | 108.431 |
| 122 | `851bbe1` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683167622) | [15507647708](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683167622/artifacts/15507647708) | 108.431 |
| 121 | `a970b13` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683137571) | [15506037037](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683137571/artifacts/15506037037) | 108.431 |
| 120 | `c2219ef` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683071070) | [15508685145](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683071070/artifacts/15508685145) | 108.429 |
| 119 | `653e5dc` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683041925) | [15508700240](https://github.com/yashrajnetke/aihealthcare/actions/runs/46683041925/artifacts/15508700240) | 108.429 |
| 118 | `2dc503d` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46682935341) | [15505761866](https://github.com/yashrajnetke/aihealthcare/actions/runs/46682935341/artifacts/15505761866) | 108.429 |
| 117 | `4783b00` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46682793265) | [15505791961](https://github.com/yashrajnetke/aihealthcare/actions/runs/46682793265/artifacts/15505791961) | 108.429 |
| 116 | `1df8ff1` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46680514354) | [15504654866](https://github.com/yashrajnetke/aihealthcare/actions/runs/46680514354/artifacts/15504654866) | 108.429 |
| 115 | `16b9c8c` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46680314466) | [15504073987](https://github.com/yashrajnetke/aihealthcare/actions/runs/46680314466/artifacts/15504073987) | 108.425 |
| 114 | `e357fa2` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46679202164) | [15505188180](https://github.com/yashrajnetke/aihealthcare/actions/runs/46679202164/artifacts/15505188180) | 106.959 |
| 113 | `3488248` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46678813684) | [15505232947](https://github.com/yashrajnetke/aihealthcare/actions/runs/46678813684/artifacts/15505232947) | 106.960 |
| 111 | `e761bb5` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46675553298) | [15504150172](https://github.com/yashrajnetke/aihealthcare/actions/runs/46675553298/artifacts/15504150172) | 106.960 |
| 110 | `9d9db8e` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46674956337) | [15503096097](https://github.com/yashrajnetke/aihealthcare/actions/runs/46674956337/artifacts/15503096097) | 106.938 |
| 106 | `dfdddc2` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46673966745) | [15502748185](https://github.com/yashrajnetke/aihealthcare/actions/runs/46673966745/artifacts/15502748185) | 106.926 |
| 105 | `1893831` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46672971117) | [15502891993](https://github.com/yashrajnetke/aihealthcare/actions/runs/46672971117/artifacts/15502891993) | 106.925 |
| 104 | `1c92d32` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46667958281) | [15499142785](https://github.com/yashrajnetke/aihealthcare/actions/runs/46667958281/artifacts/15499142785) | 106.918 |
| 103 | `ab2be5e` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46667446212) | [15499167440](https://github.com/yashrajnetke/aihealthcare/actions/runs/46667446212/artifacts/15499167440) | 102.984 |
| 100 | `f661402` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46658326214) | [15493962078](https://github.com/yashrajnetke/aihealthcare/actions/runs/46658326214/artifacts/15493962078) | 83.080 |
| 99 | `88c0c38` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46658237223) | [15494810579](https://github.com/yashrajnetke/aihealthcare/actions/runs/46658237223/artifacts/15494810579) | 83.080 |
| 98 | `7961c0f` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46658050992) | [15494271352](https://github.com/yashrajnetke/aihealthcare/actions/runs/46658050992/artifacts/15494271352) | 83.080 |
| 97 | `16c0956` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657088782) | [15493451296](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657088782/artifacts/15493451296) | 81.710 |
| 96 | `531eb99` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657034629) | [15493571415](https://github.com/yashrajnetke/aihealthcare/actions/runs/46657034629/artifacts/15493571415) | 81.710 |
| 95 | `afd0805` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656986644) | [15494465012](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656986644/artifacts/15494465012) | 81.710 |
| 94 | `76cad16` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656918882) | [15490959799](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656918882/artifacts/15490959799) | 81.710 |
| 93 | `e0e4459` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656881134) | [15490624822](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656881134/artifacts/15490624822) | 81.710 |
| 92 | `3e31470` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656829873) | [15493990311](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656829873/artifacts/15493990311) | 81.710 |
| 91 | `c690293` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656823758) | [15493675963](https://github.com/yashrajnetke/aihealthcare/actions/runs/46656823758/artifacts/15493675963) | 81.691 |
| 90 | `7342bdc` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655762357) | [15490713872](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655762357/artifacts/15490713872) | 80.823 |
| 89 | `f7428a9` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655706367) | [15492369569](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655706367/artifacts/15492369569) | 80.823 |
| 88 | `eb6d83d` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655676820) | [15491969074](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655676820/artifacts/15491969074) | 80.823 |
| 87 | `4a09a3b` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655618734) | [15492735821](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655618734/artifacts/15492735821) | 80.823 |
| 86 | `379f2df` | [Failed workflow](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655569693) | [15492955030](https://github.com/yashrajnetke/aihealthcare/actions/runs/46655569693/artifacts/15492955030) | 80.823 |
| 50 | `205914f` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645425733) | [15486564151](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645425733/artifacts/15486564151) | 75.930 |
| 49 | `1015596` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645418506) | [15487572887](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645418506/artifacts/15487572887) | 75.930 |
| 48 | `7f67671` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645355562) | [15487757994](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645355562/artifacts/15487757994) | 75.930 |
| 47 | `43251fd` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645348395) | [15487093113](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645348395/artifacts/15487093113) | 75.930 |
| 46 | `2a460a2` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645338276) | [15487417841](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645338276/artifacts/15487417841) | 75.910 |
| 44 | `cfe13fb` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645265813) | [15487422803](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645265813/artifacts/15487422803) | 75.610 |
| 43 | `c70eb05` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645256936) | [15487042929](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645256936/artifacts/15487042929) | 75.610 |
| 42 | `808de06` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645249409) | [15487157867](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645249409/artifacts/15487157867) | 75.610 |
| 41 | `69ff8c3` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645243145) | [15488045660](https://github.com/yashrajnetke/aihealthcare/actions/runs/46645243145/artifacts/15488045660) | 75.610 |
| 40 | `31816d9` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46612509335) | [15468563453](https://github.com/yashrajnetke/aihealthcare/actions/runs/46612509335/artifacts/15468563453) | 75.610 |
| 39 | `693ae2a` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46612485775) | [15467898439](https://github.com/yashrajnetke/aihealthcare/actions/runs/46612485775/artifacts/15467898439) | 75.603 |
| 38 | `a28e00d` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46612477943) | [15468798940](https://github.com/yashrajnetke/aihealthcare/actions/runs/46612477943/artifacts/15468798940) | 75.603 |
| 37 | `9bc3e5c` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611651294) | [15469257299](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611651294/artifacts/15469257299) | 75.602 |
| 36 | `979f8bf` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611310788) | [15468341828](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611310788/artifacts/15468341828) | 75.601 |
| 35 | `a60fe65` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611280614) | [15467782818](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611280614/artifacts/15467782818) | 75.601 |
| 34 | `754def7` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611271551) | [15468197323](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611271551/artifacts/15468197323) | 75.585 |
| 33 | `02c0b66` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611264983) | [15468271768](https://github.com/yashrajnetke/aihealthcare/actions/runs/46611264983/artifacts/15468271768) | 75.585 |
| 32 | `74e01b2` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579662654) | [15454755876](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579662654/artifacts/15454755876) | 75.126 |
| 31 | `837d0fe` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579658485) | [15454691573](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579658485/artifacts/15454691573) | 75.126 |
| 30 | `b0f745e` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579652409) | [15454945854](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579652409/artifacts/15454945854) | 75.126 |
| 29 | `ee8a325` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579619536) | [15455090273](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579619536/artifacts/15455090273) | 75.125 |
| 28 | `e3a0441` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579529145) | [15454726080](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579529145/artifacts/15454726080) | 75.125 |
| 27 | `9018532` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579524372) | [15454736159](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579524372/artifacts/15454736159) | 75.125 |
| 26 | `ae38e64` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579518722) | [15454124358](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579518722/artifacts/15454124358) | 75.125 |
| 25 | `be764b6` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579493332) | [15453534855](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579493332/artifacts/15453534855) | 75.120 |
| 24 | `6665cdb` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579199349) | [15454490688](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579199349/artifacts/15454490688) | 75.120 |
| 23 | `a69dd19` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579178394) | [15453434774](https://github.com/yashrajnetke/aihealthcare/actions/runs/46579178394/artifacts/15453434774) | 75.120 |
| 21 | `af26c48` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46578773901) | [15453359187](https://github.com/yashrajnetke/aihealthcare/actions/runs/46578773901/artifacts/15453359187) | 75.120 |
| 20 | `e6a6274` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46578768106) | [15453713414](https://github.com/yashrajnetke/aihealthcare/actions/runs/46578768106/artifacts/15453713414) | 75.120 |
| 19 | `614f77f` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46578753786) | [15454271422](https://github.com/yashrajnetke/aihealthcare/actions/runs/46578753786/artifacts/15454271422) | 75.106 |
| 18 | `2178159` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46551658220) | [15440714407](https://github.com/yashrajnetke/aihealthcare/actions/runs/46551658220/artifacts/15440714407) | 75.106 |
| 17 | `b235de7` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46551648598) | [15440964859](https://github.com/yashrajnetke/aihealthcare/actions/runs/46551648598/artifacts/15440964859) | 74.898 |
| 16 | `46add6d` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46541855548) | [15435694921](https://github.com/yashrajnetke/aihealthcare/actions/runs/46541855548/artifacts/15435694921) | 74.898 |
| 15 | `b8405c6` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46469295303) | [15401324274](https://github.com/yashrajnetke/aihealthcare/actions/runs/46469295303/artifacts/15401324274) | 74.902 |
| 14 | `8306996` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46460771935) | [15398741600](https://github.com/yashrajnetke/aihealthcare/actions/runs/46460771935/artifacts/15398741600) | 74.902 |
| 13 | `1096b7d` | [Success](https://github.com/yashrajnetke/aihealthcare/actions/runs/46454155847) | [15397207513](https://github.com/yashrajnetke/aihealthcare/actions/runs/46454155847/artifacts/15397207513) | 74.902 |

</details>

## Testing evidence and pending development

- [Android CI #134 at original audit](https://github.com/yashrajnetke/aihealthcare/actions/runs/46684712048) — all current build/backend and signed-out emulator jobs passed.
- [Combined appearance and inbox #116](https://github.com/yashrajnetke/aihealthcare/actions/runs/46680514354) — 53 Flutter tests reported in checkpoint, backend/build/signing/signed-out emulator passed.
- [Firebase emulator CI](https://github.com/yashrajnetke/aihealthcare/actions/runs/46681826738) — rule and appointment suites passed; checkpoint records five rule tests and one appointment transaction test. Uses isolated demo project and actual callable handler, not deployed HTTP transport.
- [Verification recovery CI](https://github.com/yashrajnetke/aihealthcare/actions/runs/46681704879) — independent Flutter checks passed; live verification not tested.
- [Appointment retry CI](https://github.com/yashrajnetke/aihealthcare/actions/runs/46681780870) — independent checks passed; integration reconciliation required.

| Open PR at audit | Work | Status |
|---|---|---|
| [#1](https://github.com/yashrajnetke/aihealthcare/pull/1) | Appointment retry recovery | Independent CI passed; overlap with #2 needs reconciliation |
| [#2](https://github.com/yashrajnetke/aihealthcare/pull/2) | Reserved appointment consistency | Review and fresh CI pending |
| [#3](https://github.com/yashrajnetke/aihealthcare/pull/3) | AI response hardening | Review and fresh CI pending |
| [#6](https://github.com/yashrajnetke/aihealthcare/pull/6) | AI input privacy tests | 6 local Node tests passed; integration pending |
| [#7](https://github.com/yashrajnetke/aihealthcare/pull/7) | Skip registry-only Android builds | Review pending |
| [#8](https://github.com/yashrajnetke/aihealthcare/pull/8) | OCR label rejection | Flutter tests not yet run |
| [#9](https://github.com/yashrajnetke/aihealthcare/pull/9) | Local AI draft and consent clearing | Draft; widget tests not yet run |
| [#10](https://github.com/yashrajnetke/aihealthcare/pull/10) | Automated PR checks | CI verification pending |
| [#11](https://github.com/yashrajnetke/aihealthcare/pull/11) | AI question/model validation | 4 local Node tests passed; integration pending |
| [#12](https://github.com/yashrajnetke/aihealthcare/pull/12) | Self-reported prescription backend | Draft; policy assertions reported, full Node/emulator and UI integration pending |

## Development setup and safe configuration

Use Flutter stable with Dart 3.8+ required by the pinned Health Connect dependency, Android SDK/Java compatible with Flutter, and Node.js 22 for backend tests. Review the exact [Android CI workflow](.github/workflows/android.yml), which generates/configures Android project files and injects required Firebase settings. Do not assume a plain local build has the registered signing key or Firebase setup.

```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
npm test --prefix functions
```

For emulator commands see [emulator-tests/README.md](emulator-tests/README.md). For approved backend configuration see [health education deployment](functions/DEPLOYMENT.md) and [appointment service contract](functions/APPOINTMENTS.md). Do not deploy existing draft rules over production, commit secrets or use real patient data in tests. No deployment is authorized by this README.

## Project checkpoints

- [Development status](DEVELOPMENT_STATUS.md)
- [Session registry](coordination/SESSION_REGISTRY.json)
- [Task registry](coordination/TASK_REGISTRY.json)
- [Build history](coordination/BUILD_HISTORY.md)
- [Test results](coordination/TEST_RESULTS.md)
- [All workflow runs](https://github.com/yashrajnetke/aihealthcare/actions)
- [Open pull requests](https://github.com/yashrajnetke/aihealthcare/pulls)

Next priorities: integrate and validate outstanding PRs, resolve Figma access and onboarding, obtain authorized read-only Firebase configuration verification, perform actual account/AI/provider tests, complete clinical record/prescription and notification flows, then verify release signing, size and physical-device functionality.

**Audit limitation:** this is a point-in-time repository, workflow and APK metadata audit, not an independent clinical, security or physical-device certification. No production data, application code, build settings or Firebase rules were changed by this documentation update.
