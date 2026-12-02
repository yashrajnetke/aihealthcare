# AI Health Care Plus — integration acceptance checklist

Development branch: feature/master-provider-app, PR #32. Patient package com.diems.aih; staff package com.diems.aihplus. Shared Firebase target aihc-81ac1. Offline developer package is intentionally isolated.

## Verified baseline
At revision 982f49a30cfb38c8e1465baa5f980a7fca386397, independent validation (46814940253), Firebase emulator rules and transactions (46814940480), and Plus provider emulator, policy and developer fixture jobs (46814940297) succeeded. This is not live deployment or device verification.

## Current implementation / acceptance
- [x] Hospital and directed blood request round-trip tests on baseline, including organization boundaries and grant revocation.
- [x] Appointment field mapping and confirmation round-trip emulator test on baseline.
- [x] Scoped stock counts and revision conflicts, physical bed review, independent doctor approval tests on baseline.
- [x] Credential reviewer queue UI and backend: provider emulator, policy, developer fixture and independent validation passed at 364b81f6847c09a0fcc1b83ca321a4f263acbf4d; APK/device verification separate.
- [ ] Verify latest staff APK build and installation; production release signing and device testing.
- [ ] Verify actual patient and staff identity, real organization onboarding and TOTP enrollment.
- [ ] Strengthen legacy provider appointment endpoints in coordination with existing appointment PRs; patient requests must not rely on a client-side gate.
- [ ] Review directed-blood composite indexes against existing live indexes; provision required indexes without deleting existing ones.
- [ ] Merge reviewed changes, deploy authorized Firebase functions/rules/indexes and verify actual live callable transport.
- [ ] Measure two-device foreground latency and network recovery; five-second polling is a target, not a guaranteed delivery SLA.
- [ ] FCM background delivery with privacy-safe payloads, registration, retries and notification routing.
- [ ] Doctor schedule management: implemented source and emulator/widget tests; latest CI pending. Requires approved provider profile and appointment slot composite index.
- [ ] Consent-bound administrative appointment messaging: implemented source in both apps with fixed templates, patient revocation, scoped authorization and emulator tests; latest CI pending. Not free-text clinical messaging.
- [ ] Consent-bound clinical reports/prescriptions, broader secure communication, verified organization provisioning and remaining admin workflows.
- [ ] Full accessibility, UI parity and physical-device acceptance.

Never use offline demo credentials for the live project. Do not seed fictional hospitals, doctors or patient records into production. No claim of production readiness or all-feature completion until the unchecked acceptance gates are satisfied.
