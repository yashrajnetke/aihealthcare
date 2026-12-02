# Hospital resource availability — integration contract

The module exports a factory registered in functions/index.js on this branch. The patient dashboard and provider account page route to lib/hospital_resources.dart. Do not deploy until integration and live configuration gates are satisfied.

Server-managed collections:
- hospitalResourceStaffV1/{uid}: active boolean, facilityId string. Only authorized administrators provision staff after independent facility verification.
- hospitalResourceFacilitiesV1/{id}: active boolean, name, canonical lowercase cityKey.
- hospitalResourceReportsV1/{id}: current hospital-reported counts, server timestamp and city key.
All are denied to direct clients under the existing default-deny Firestore rules. Confirm deployed rules separately before release.

Callable getHospitalResourceAssignmentV1: verified staff account returns its assigned active facility only.
Callable publishHospitalResourcesV1: verified account, assigned active staff, active facility, explicit attestation and three integer counts (generalBeds, icuBeds, ventilators).
Callable listHospitalResourcesV1: verified account, city input, bounded query and active facility validation. Expired reports (30 minutes) excluded; zero counts remain valid. A partial response must not be treated as a comprehensive search. The patient UI must show timestamp, expiration, non-reservation notice and unknown availability when no fresh report exists.

The list callable limits each verified account to five searches per minute using a server-only quota document. Flutter UI rejects malformed responses, removes expired results, clears results on resume and requires staff attestation. Policy, widget and isolated Firestore callable tests are included; CI execution remains to be verified. Next gates: App Check and cost review; verified staff enrollment process; live deployment and end-to-end device tests using synthetic data only. Do not interpret availability as admission, clinical suitability or guaranteed access.
