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

## Integration batch — 2026-12-01 (INT-004)

- INT-002 / PR #7: [CI 46697811416](https://github.com/yashrajnetke/aihealthcare/actions/runs/46697811416) passed Flutter analysis/test and backend syntax/npm test on 20aa9c41ba0e5f714d0ed80b2c195f39d3d97c5f. Reviewed disjoint patch; merged eb49898b1103be83f9e0dedfd6d3edcd9d26c83d.
- QA-004 / PR #14: [CI 46697899643](https://github.com/yashrajnetke/aihealthcare/actions/runs/46697899643) passed Flutter analysis/test and backend syntax/npm test on 978c34c07bb61efb75afd090f7073d5ad038c59c. Reviewed disjoint patch; merged e9749a2f81ec540019327bf83e5b25c8b88875f7.
- AI-005 / PR #15: [CI 46698112565](https://github.com/yashrajnetke/aihealthcare/actions/runs/46698112565) passed Flutter analysis/test and backend syntax/npm test on 3c5ad0777d16cf9ea76f9fd0a2a203a820bda6a1. Reviewed disjoint patch; merged 6a460d1229dbdb9171ce3f46f69fd9e7f06a3a27.
- UI-002 / PR #16: [CI 46698181647](https://github.com/yashrajnetke/aihealthcare/actions/runs/46698181647) passed Flutter analysis/test and backend syntax/npm test on 136c862bfa12412b1b5f5c1e76504f3a0844cf07. Reviewed disjoint patch; merged 40efdde64b95fbd70b22ad1db6118a4dffed7e9a.
- QA-005 / PR #17: [CI 46698370245](https://github.com/yashrajnetke/aihealthcare/actions/runs/46698370245) passed Flutter analysis/test and backend syntax/npm test on 9546f44d236443d5fed8af865f1c7d622180cca2. Reviewed disjoint patch; merged 2ebbb11eac485571c2409cd6d52db7eba00849f8.

Combined integration build and physical/live service acceptance not verified in this execution. No production Firebase changes.

## INT-005 — 2026-12-01
- PR #25 (AI-006): Exact PR head: backend syntax/npm test, Flutter analyze/test passed in run 46700927750; reviewed two-file patch and disjoint intervening coordination changes; merged. Combined CI 46702266560/46702270033/46702266583 not yet verified. Merge 42984f97ef2fb53a6b5223a160c0c1713976777d.
- PR #24 (QA-007): Exact PR head: Firebase emulator rules and appointment transactions passed run 46700806827; independent backend and Flutter jobs passed run 46700806937. Three-file patch and existing donation client fields reviewed; intervening AI quota and coordination changes disjoint. Combined CI 46702388988/46702388245 pending; no production rules deployed. Merge 01c0b68fbe8aa264e909d4cca9ba37aba899c6c5.
- Previous combined Android run 46700137702 on 2ebbb11eac485571c2409cd6d52db7eba00849f8 reported success. No live Firebase, Gemini, or physical-device test performed in this execution.

## INT-006 — 2026-12-01
- BE-006 / PR #22: [CI 46700726828](https://github.com/yashrajnetke/aihealthcare/actions/runs/46700726828) passed Flutter analysis/test and backend syntax/npm test on 119eff05b15dd4b07cda607e4c68c31b78017079. Reviewed patch and base drift; merged 814f38c23459a0a57d0397b93747de572b0b9fee.
- UI-003 / PR #19: [CI 46700401488](https://github.com/yashrajnetke/aihealthcare/actions/runs/46700401488) passed Flutter analysis/test and backend syntax/npm test on 1b804548a3265c964f933a2ea0c4d9f618eaa0ce. Reviewed patch and base drift; merged 3b8fbb96035537c5c72335bc3f4a03dd318e09f2.
- QA-006 / PR #18: [CI 46700315882](https://github.com/yashrajnetke/aihealthcare/actions/runs/46700315882) passed Flutter analysis/test and backend syntax/npm test on 45ab62e80ec945faee0a07a35f4417dcc171beae. Reviewed patch and base drift; merged 233b879127d5930ee94b19dc6ef67e439c069f23.
- BD-001 / PR #23: [CI 46700796556](https://github.com/yashrajnetke/aihealthcare/actions/runs/46700796556) passed Flutter analysis/test and backend syntax/npm test on 1aa48f9d11173b2d5f48d648b76c80d2ae055fbb. Reviewed patch and base drift; merged be87cad9079e8f8ff78d200cf2ce95e494c6ce92.
- HT-001 / PR #26: [CI 46700953876](https://github.com/yashrajnetke/aihealthcare/actions/runs/46700953876) passed Flutter analysis/test and backend syntax/npm test on e8bc30bb54fc72153d30cacbbe04ef06be0813cd. Reviewed patch and base drift; merged a8367d93c7e766aaaccf863f8ae8cef3838e4d50.
- Combined Android [46703226490](https://github.com/yashrajnetke/aihealthcare/actions/runs/46703226490) in progress at final feature merge. Earlier combined emulator run 46702388988 and backend run 46703141883 passed. No live Firebase changes or physical-device tests.
