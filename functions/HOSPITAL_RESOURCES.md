# Hospital resource availability — integration contract

The module exports a factory, not yet wired into functions/index.js (shared file under existing review).
Integrate via Object.assign(exports, require('./hospital_resources')(db)) only after review and integration tests.

Server-managed collections:
- hospitalResourceStaffV1/{uid}: active boolean, facilityId string. Only authorized administrators provision staff after independent facility verification.
- hospitalResourceFacilitiesV1/{id}: active boolean, name, canonical lowercase cityKey.
- hospitalResourceReportsV1/{id}: current hospital-reported counts, server timestamp and city key.
All are denied to direct clients under the existing default-deny Firestore rules. Confirm deployed rules separately before release.

Callable publishHospitalResourcesV1: verified account, assigned active staff, active facility, explicit attestation and three integer counts (generalBeds, icuBeds, ventilators).
Callable listHospitalResourcesV1: verified account, city input, bounded query and active facility validation. Expired reports (30 minutes) excluded; zero counts remain valid. A partial response must not be treated as a comprehensive search. The patient UI must show timestamp, expiration, non-reservation notice and unknown availability when no fresh report exists.

Next gates: callable transaction/emulator tests including unauthorized cross-facility writes, deactivation and expiry; read quota/App Check and cost review; verified staff enrollment process; patient and authorized provider Flutter screens; live deployment and end-to-end device tests using synthetic data only. Do not interpret availability as admission, clinical suitability or guaranteed access.
