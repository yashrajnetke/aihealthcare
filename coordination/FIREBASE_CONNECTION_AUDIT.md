# Firebase connection audit for AIHC and AI Health Care Plus

Reviewed on 2026-12-10 against patient integration commit
`8bb37959dd347b3f57ea88680f9484f6f4a617a4`, Plus pilot PR #58 at
`647700a6020bf4164af6035041b3035bf0587592`, and the reminder backup change
in this branch. The existing live project stays on Spark. The source
connection, passing emulator test and live device verification are different
things. No live rules, documents, billing or credentials were edited.

## Auth and direct Firestore

| Feature | Connection in source | Remaining release proof |
|---|---|---|
| Email/password signup and login, email verification, reset, sign-out | Firebase Auth via [backend](../lib/backend.dart) and [auth gate](../lib/auth_gate.dart). | Fresh login, signup and reset/verification delivery on an authorized test device. Signed-out smoke is not a signed-in check. |
| Google login and phone OTP/linking | Firebase Auth credential exchange through [Google](../lib/backend.dart) and [phone](../lib/phone_access.dart) SDKs. | Device/provider settings and real Google/OTP result. Correct signing does not verify either flow. |
| Patient profile and manual/autofill edits | Owner document in [Firestore](../lib/profile.dart). | Confirm deployed owner rules and signed-in save/read. OCR only populates fields for user review. |
| Donor registration and group/city search | [Firestore donor availability](../lib/donors.dart) and consent controls. | Verify deployed ownership and real registered-donor search, including Maharashtra/Bihar city disambiguation. This is not a promise of availability. |
| Private blood drafts and confirmation | [Owner Firestore collection](../lib/blood_requests.dart). | Verify deployed owner rules and signed-in save/read. Saving a draft sends nothing. |
| Self-reported donation and visit history | Owner-scoped [donations](../lib/donation_history.dart) and [visits](../lib/visit_history.dart) Firestore collections. | Confirm live CRUD against reviewed rules. Self-reported history is not a provider-certified record. |
| Private family plans and recurring care | [Opt-in Spark Firestore mode](../lib/private_care_planner.dart); the separate callable mode needs deployed Functions. | Verify the intended mode and live owner-only access. No clinical bookings are created. |
| Private prescription text | [Opt-in Spark Firestore mode](../lib/prescription_records.dart); self-reported text, not a verified medical attachment or clinician-issued prescription. | Verify the intended mode and live owner-only access. |
| Personal, time-limited location sharing | [Firestore](../lib/safety_share.dart), with scoped identity/expiry and separate user consent. | Live grant expiry, foreground-only behavior, deployed rules and access from a second test device. |
| General local reminders and account backup | Android schedules and cancels locally. This change adds [manual owner-only Firebase backup](../lib/reminder_backup.dart) of one future date/time. Restore previews it, then the user schedules separately. | Review staging/deployed rules before enabling real-account backup. Validate on two test devices with notification permissions and no medical details. |
| Plus staff sign-in | Firebase Auth with [TOTP handling](../master_app/lib/main.dart) and separate staff grant checks. | Real authenticator enrollment/sign-in, deactivation and expiry on an actual staff device. Synthetic claims are not device MFA. |
| Spark blood-bank foreground review | Separate [PR #58](https://github.com/yashrajnetke/aihealthcare/pull/58) uses bounded Firestore queries, patient ownership and TOTP/verification. CI and a configured Plus debug APK passed. | Not in the patient integration build. Review staging indexes/rules, try a source-matched two-device pair and measure request/status; no emergency dispatch, reservations, push or bed support in this pilot. |

## Server-backed code and gaps

| Feature | Connection in source | Remaining release proof |
|---|---|---|
| Community donor matching, invitation inbox, response and approximate donor map | [Callable](../functions/index.js) workflows, with [owner Firestore feeds](../lib/community_blood.dart) and consent/ranking. | Deployed authorized backend and real consent/visibility verification. Staff and clinicians determine medical eligibility. |
| Directed blood bank and hospital bed requests | [Blood-bank](../lib/directed_blood_requests.dart) and [bed booking](../lib/hospital_bed_booking.dart) callables; isolated authenticated transport and provider tests exist. | Live endpoints, verified facilities and matched patient/Plus requests/status. A private draft is not a reservation. |
| Doctor availability, appointment requests, status notices and messaging | [Appointment client](../lib/appointments.dart), [inbox](../lib/appointment_inbox.dart) and [staff schedule](../master_app/lib/doctor_schedule.dart) use the authenticated backend. | Deployed server authorization, verified providers and signed-in round trips. Interactive Maps search is not the provider directory. |
| Provider-issued prescriptions, clinical records and hospital inventory/scheduling | [Clinical client](../lib/clinical_records.dart), [Plus clinical client](../master_app/lib/clinical_records.dart), [hospital resources](../lib/hospital_resources.dart) and Plus provider callables. | Clinical role and consent checks, reviewed deployment and actual end-to-end workflow. |
| Gemini multilingual education | [Client](../lib/health_chat.dart) calls a guarded [server function](../functions/index.js). | Authorized server deployment, configured model/secret and consent-led test. No on-device secret or diagnostic claim. |
| FCM, donor alerts and server appointment reminders | [Patient](../lib/push_settings.dart) / [staff](../master_app/lib/push_settings.dart) FCM client code plus trusted token registration and delivery functions. | FCM itself is a no-cost product; existing trusted sender still needs a deployed backend. Verify opt-in, revocation and foreground/background test receipt. Do not put sending credentials into an app. |
| Report/PDF attachments or provider file sharing | No shipped Cloud Storage attachment workflow. [OCR](../lib/document_profile_import.dart) is on-device profile entry; visit and prescription text are distinct. | Cloud Storage for Firebase requires Blaze. Do not move clinical files into permissive Firestore documents or public links. |
| Blood portal web companion | [Portal configuration](../firebase.blood-portal.json), Firebase Auth and authorized data paths in source. | Separate Hosting target, signed-in browser test and endpoint validation. No claim it is deployed. |
| ABHA and digital referral | [Official-service links](../lib/official_health_services.dart) only; not ABHA sign-in, record retrieval or end-to-end electronic referral. | Requires sanctioned partner setup, user consent and tested integration. |

## Deliberately local or external

- Theme, feature search, onboarding and in-app guide do not require Firebase.
- Android Health Connect and profile OCR process data on the device. Firebase
  backup for these health readings or documents is not enabled.
- External Maps/OpenStreetMap, public directory data, local GPS/reverse
  geocoding, the system dialer and public government-service links do not
  need Firebase. Private location sharing is a separate, consenting flow.
- Android reminder notifications remain device-local, even with a time
  backup. Full voice navigation is outside the implemented typed search.
- A connection should not require copying private device data to a server
  unless the requested workflow needs it and the person opts in.

Firebase references: [plans](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans),
[Functions deployment](https://firebase.google.com/docs/functions/get-started),
[Storage billing requirements](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024).

## Reminder backup staging check

The backup controls are off in ordinary APKs. They default to enabled in a
staging build (or explicitly with `--dart-define=AIHC_REMINDER_BACKUP=true`).
A configuration with this change's reviewed rules must use a verified test
account to create, replace, load and delete only the `general` metadata
record. A second account must not read it; an unavailable server must not
show a successful save. An expired backup must not schedule a notification.
With one account on two test devices, confirm only the time is restored
until **Schedule reminder** or **Replace reminder** is tapped. Local
cancellation and backup deletion are intentionally independent. No FCM,
Cloud Functions, upload of clinical content or live patient fixtures are
required for this Firestore-only feature.
