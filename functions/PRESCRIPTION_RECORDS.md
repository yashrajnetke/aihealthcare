# Private self-reported prescription records (not deployed)

This module stores only patient-transcribed titles and instructions from existing prescriptions. It does not prescribe, recommend dosing, issue clinician prescriptions, interpret medication safety, or upload scans. Records are sensitive health information. Require explicit user consent and a verified Firebase email account.

- `savePrescriptionRecordV1`: exact fields `requestId` (client-generated random 20–80 character URL-safe ID, reuse after lost response), `title` (1–120 characters), `instructions` (0–500 characters, as written), `prescribedOn` (valid ISO calendar date, no more than one day ahead of UTC to accommodate local dates), `consent: true`. Returns server-projected record. Same ID and identical normalized fields return the existing record; conflicting ID rejected. After deliberate deletion, never automatically retry an old creation.
- `listPrescriptionRecordsV1`: empty object; returns up to 100 records for the signed-in account only.
- `deletePrescriptionRecordV1`: exact fields `id`, `confirmed: true`; deletes only the caller's record. No identifier or owner fields accepted.

Server path: `prescriptionRecordsV1/{verifiedUid}/records/{requestId}`, default-denied to direct client requests under repository rules. Firestore transaction caps account at 100 records. No credentials or patient content in logs. No provider read access. Review existing deployed rules for overlapping grants; verify retention, healthcare privacy and access policy before use. Client should clear cached records on sign-out and avoid displaying instructions in notifications. No production writes or deployments.

Integration owner: review and add `Object.assign(exports, require('./prescription_records').prescriptionFunctions(db));` to the existing functions entry point only after review. Coordinate UI route and consent flow; use synthetic tests only. Run real isolated Firestore emulator concurrency/authorization/limit checks before deployment. Unit fixtures exercise handler logic and store paths, not real Firebase behavior. This PR does not edit shared exports, routes or rules.
