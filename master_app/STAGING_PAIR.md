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

## Device acceptance

1. Install both APKs. Confirm both display STAGING before signing in. Use the
   synthetic patient and authorized, TOTP-enrolled staff accounts.
2. **Blood bank:** On patient home, choose **Write to a verified blood bank**,
   not the community invitation action. Submit the synthetic request; on Plus
   open the assigned blood bank queue. Compare request ID, targeted bank, blood
   group, component, units and state. Acknowledge in Plus and verify the
   patient's state changes to acknowledged. Directed requests do not include the
   urgency field from community invitations.
3. **Hospital bed:** Submit a bed request and observe the assigned hospital queue
   in Plus. Compare the request ID, hospital and bed type. Confirm a synthetic
   bed in Plus and verify the patient's status; exercise admission separately.
4. In each flow, leave the staff dashboard foregrounded and do not tap refresh.
   Use one clock to record when the patient submits and when the matching request
   first renders in Plus. Repeat across different offsets in the normal
   five-second polling cycle. Measure reconnect recovery separately; do not
   combine it with normal timing or imply push receipt from a queue refresh.
5. Record project alias (not credentials), exact Git revision, app IDs, Android
   versions, workflow and synthetic request ID, matching fields, submit time,
   first render time, elapsed time, returned state and reconnect outcome.
   Use only dummy records and keep logs free of sensitive identifiers.

The isolated Firestore suite verifies handler behavior and organization boundaries;
it does not prove two-device transport, staff sign-in, push delivery, or latency.

## Free transport check before staging

The Plus CI workflow runs Auth, Firestore and Functions emulators with the
`demo-aihealthcare` project. The patient SDK signs in with synthetic Auth
accounts and calls the same HTTP callable exports used by Android. This checks
blood-bank and hospital-bed requests, owner isolation and rejection without
the required authorization. It does not verify real TOTP enrollment,
staff-side rendering, the network between two phones, push delivery or
production. Do not substitute emulator credentials for live staff accounts
or relax the second-factor requirement.
