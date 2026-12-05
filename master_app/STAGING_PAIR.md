# Isolated patient-to-Plus Android test

Use a separate, approved Firebase project with synthetic data only. Register
`com.diems.aih.staging` and `com.diems.aihplus.staging` in that same project.
Enable email/password and Identity Platform TOTP, provision a verified
synthetic patient and an enrolled synthetic staff user, and grant the staff
user access to a synthetic hospital. The staging backend must already have the
reviewed rules, indexes and callables for this revision. The build command does
not provision or deploy anything. Never use `aihc-81ac1`, real accounts or real
patient data for this test.

Download the Android Firebase client JSON containing both staging registrations.
Keep it outside the checkout. From the wanted commit, with Flutter and the
Android SDK already installed, run:

```sh
python3 tool/build_staging_pair.py \
  --project YOUR_APPROVED_PROJECT_ID \
  --config /path/to/staging-google-services.json \
  --out /path/to/new-staging-pair
```

The tool builds two debug APKs from the same Git revision, uses different
application IDs from the standard builds, and records the project and revision
in `build-info.json`. Both apps show a STAGING banner. Patient staging uses
email/password; Google sign-in and push delivery are not part of this test.
The staff app retains normal server-side authorization and TOTP requirements.

Install both APKs and verify that each shows STAGING before signing in.
Use the patient screen to submit a synthetic bed request and the assigned
staff queue to observe it without manual refresh. Record submit time, first
visible render time, request ID and matching displayed fields using one
clock. Repeat across the polling interval, then confirm a bed in Plus and
verify the resulting patient status. Run a separate reconnect scenario.
Record the environment, build revision and observed times; do not infer
real-device latency from Firebase emulator tests.
