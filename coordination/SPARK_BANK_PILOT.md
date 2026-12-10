# Spark bank review pilot

This is an isolated opt-in workflow, not a replacement for directedBloodRequestsV1. The patient and Plus screens use the same Firestore path. No Cloud Functions or FCM are required for foreground updates.

Before deployment: compare and review existing deployed rules; use synthetic accounts in a staging project; verify TOTP availability without changing Firebase billing. A trusted administrator must provision an active verifiedBloodBanksV1/{bank} record, matching sparkBankDirectoryV1/{bank} document containing only active: true and name, and an active masterProviderMembersV1 grant with role bloodBank, duty stockManager, organizationId, accessUntilMs and minAuthTime. Do not put private staff details in the directory. Never permit clients to create grants or directory entries. No production provisioning is performed by this PR.

The pilot allows one immutable review record per patient per bank. The patient may cancel; authorized staff may acknowledge, decline or close. No clinical allocation, inventory management, emergency alerts, background push, automated quota enforcement across banks, actor-level audit log, retention policy or repeat-request support is provided. Do not use for real patients until these gaps and security/privacy review are resolved. Staff see actionable requests newest-first, separate from recently updated closed, declined, and canceled history. A server-confirmed page shows up to 25 records and reads one lookahead record to expose the next page. Patients open their own status via the facility code. The client rejects cached and pending-write snapshots as confirmed server status. Real-device timing is unmeasured.

Acceptance: verify denied forged membership, wrong bank, expired MFA session, cross-account reads, immutable data and invalid transitions in emulator. Run both Flutter validations, then sign in on two staging devices and confirm a synthetic request and response. Review live grant revocation behavior and offline/privacy handling before any real deployment. Do not relax TOTP to make Spark work.

## Queue indexes and staging checklist

- Review the two collection-scoped combinations in `firestore.spark-bank-pilot.indexes.json`. Create only these missing combinations in the authorized staging project, or merge them into its already-reviewed index configuration. Do not replace an existing index file or drop existing indexes using this pilot fragment. No index deployment runs from CI.
- The index's default document-ID ordering breaks timestamp ties; the pager uses a snapshot cursor. Pages update live and are not a frozen snapshot across pages: use **Latest** to see newly submitted requests after browsing old pages.
- Seed more than 50 active and more than 50 historical synthetic reviews. Verify the newest request appears first even when its ID would sort outside the old list; walk the remaining pages, test equal timestamps, and ensure updates move rows to History. The local rules emulator verifies queries and access, not staging index availability, staff sign-in, or what an already-open device shows after grant revocation.

### Staff display protection

Plus disables persistent Firestore cache. It hides the queue in the
background and while checking staff access with a bounded server read on
entry, resume and every 30 seconds while a facility is open. A denied or
unreachable server leaves the queue hidden until a new check succeeds.
Staff review changes use a live transaction and check the last displayed
status before applying an update. These client checks do not replace the
Firestore grant or TOTP checks and do not prove immediate remote
revocation. Measure idle grant expiry, revocation, sign-out, disconnect
and return to foreground on the actual Plus device before release.
