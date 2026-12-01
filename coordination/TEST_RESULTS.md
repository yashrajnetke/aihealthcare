# Verified test results

- Android CI run 46679202164, e357fa2: backend checks, Flutter analysis/tests, registered signed debug APK and signed-out emulator smoke passed. Live authentication not verified.
- Appearance and inbox independent checks passed in 46679746349 and 46680006888; combined revision 1df8ff1 must be verified separately.
- Firebase emulator run 46681826738 pending last inspection. Do not claim pass without jobs evidence.

- 46680514354 (1df8ff1): backend, Android build and signed-out device smoke completed successfully. Artifact 15504654866.
- 46681826738 (4d0f6097): both independent Firestore rules and appointment transaction emulator jobs passed. PR #4 merged at c2219ef; repository rules only, not live rules.
- 46681704879 (3f2b1b6a): verification recovery Flutter checks passed. PR #5 merged at a970b13; live authentication unverified.
- 46681780870 (53833c7d): retry recovery backend and Flutter passed; PR #1 still awaiting overlap review with PR #2. Combined post-merge tests pending.

- PR #10 exact head de0e5b72d70c9ee1cbd3ea2dab09c9510ac7da32; run 46685810143 backend syntax/npm test and Flutter analyze/test passed; integration base changes only README and coordination. Squash merge 77d54b8114c6ee9e2a1e1345f44f5bd1d43ff45c; post-merge combined Android not yet verified.

- PR #7 refreshed against 41d5cd19; exact comparison changes only .github/workflows/android.yml, adding coordination/** and README.md to push paths-ignore. All jobs and workflow_dispatch retained. PR CI not yet returned by commit lookup; no merge until verified.
