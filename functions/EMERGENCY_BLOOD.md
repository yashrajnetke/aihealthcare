# Emergency blood coordination — backend implementation

This branch adds an initial Cloud Functions backend slice. It is deliberately **not production-ready** and must not be deployed until the security and mobile integration checklist below is completed.

## Added modules

- `emergency_blood_policy.js`: request validation, Haversine distance, exact blood-group matching, donor availability/verification gates, deduplication keys and 5/10/25/50/100 km radius progression.
- `emergency_blood.js`: callable endpoints for donor registration, FCM token registration, emergency request creation, donor response and requester cancellation/fulfillment; scheduled radius expansion; request-close notification stopping; FCM send helper.
- `emergency_blood_policy.test.js`: isolated Node tests for validation, geospatial matching, radius escalation and notification idempotency.
- `index.js`: exports the new functions without replacing existing appointment or AI exports.

## Callable API (all require Firebase Auth with verified email)

| Callable | Purpose |
|---|---|
| `registerEmergencyDonorV1` | Store donor's blood group, location, availability and explicit consent |
| `registerEmergencyDeviceTokenV1` | Register an FCM token for the signed-in user |
| `createEmergencyBloodRequestV1` | Validate and create request, then start the 5 km search |
| `respondEmergencyBloodRequestV1` | Donor accepts or marks unavailable |
| `updateEmergencyBloodRequestStatusV1` | Requester cancels or marks request fulfilled |

## Search and notification behavior

- Exact blood-group match only; no inferred compatibility.
- Donor must be marked available and server-verified before being notified.
- Haversine distance is used for 5, 10, 25, 50 and 100 km rings.
- Search advances after two minutes per ring. A donor/request pair has a stable notification document ID to prevent duplicate sends.
- Request expires after six hours. Cancelled, fulfilled and expired requests have outstanding notification records marked stopped.
- Requester receives an FCM notification when a donor accepts.
- Donor responses are stored in private server-owned documents.

## Required work before integration or deployment

1. **Firestore security rules:** add owner-scoped reads for requesters, donor-only response reads, server-only writes for request/response/notice/token collections, and tightly validated donor availability. Do not deploy the current root rules as-is; the new collections are currently denied by the default deny rule. Run emulator tests against the merged rules.
2. **FCM client:** add `firebase_messaging`, request notification permission, create the Android notification channel, register/refresh tokens through `registerEmergencyDeviceTokenV1`, handle foreground/background/terminated notification taps, and implement action buttons (View Request, I Can Donate, Not Available). The current backend sends ordinary FCM notifications; it does not implement native action buttons or Flutter notification history.
3. **Flutter screens:** replace the private-draft-only workflow with the callable request flow; collect hospital, location, contact number, blood group, units and urgency; display live request/response status; add donor consent/availability, request cancellation, hospital navigation and WhatsApp sharing.
4. **Hospital verification:** donor records default to `verified: false`. A trusted hospital/admin verification workflow and clinical eligibility check are required before any donor can be set verified. No self-attestation or AI response may establish eligibility or compatibility.
5. **Search quality:** production donor discovery needs a geospatial index/geohash strategy and bounded pagination. The initial implementation queries up to 500 same-group/available donors and filters by distance in memory; this is a bounded prototype, not a complete large-scale geo query.
6. **Delivery reliability:** FCM send errors are recorded, but durable retry/outbox processing, invalid-token cleanup tests, provider delivery metrics and race-condition emulator tests remain required.
7. **Security/privacy:** verify contact visibility, retention, location precision, App Check, rate limits, abuse controls and audit access. Donor contact details are not included in notification payloads.
8. **Testing/build:** run Node tests, Flutter analyze/tests, Firestore emulator rules and transaction tests, Android emulator interaction tests, then produce a signed APK. No live Firebase deployment, real push delivery or APK build is claimed by this branch.

## Medical safety

This system is a coordination aid, not a blood bank, clinical compatibility engine or emergency dispatch service. A treating hospital/blood bank must confirm component type, compatibility, donor eligibility and actual supply. In an emergency, contact the treating hospital and local emergency services directly.
