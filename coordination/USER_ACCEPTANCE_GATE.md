# User acceptance release gate — 10 December 2026

Owner device feedback: the current APK does not meet user acceptance. A successful CI build is not a working product.

## Required evidence before calling a release ready
- Install the exact APK on Android and confirm first launch, restart, sign-in, sign-out and account switching.
- Use two separately authorized test accounts, not real patient data, to prove every claimed patient/Plus round trip.
- Verify deployed rules and private record create/read/delete, offline recovery and duplicate prevention.
- For every mutation: loading, acknowledgment, failure, unknown result, retry without duplicate and post-restart persistence.
- Record expected vs actual result, APK commit, environment and pass/fail for each flow.
- Block production-ready claims while any promised feature is unverified or unavailable.
- Keep Spark billing unchanged. Do not deploy permissive rules or put server credentials in the app.

This patch routes private planning and prescription workflows to their existing owner-only Spark adapter by default, and clearly identifies callable workflows as unavailable instead of attempting known-disabled endpoints. The private record rules still require deployed-rule and real-account verification. Server workflows can be explicitly enabled for a configured environment using AIHC_SERVER_WORKFLOWS. This is a usability correction, not a backend deployment or proof that all features work.
