# Shared architecture contracts

- Flutter client uses Firebase Auth and callable Functions in us-central1; auth state is authoritative. No UI grants provider privileges.
- Preserve project aihc-81ac1 and package com.diems.aih. Existing deployment and data must not be altered without verified authorization.
- Appointment functions are authoritative; provider registry is server-managed. Inbox is private and refresh-based, not push delivery. Preserve existing callable names, response schemas and transaction invariants.
- AI uses server-side Gemini with explicit consent, education only, no diagnosis; no secrets in source.
- Session 01 integrates shared routing and dependencies; changes to shared files require an explicit claim. Legacy reservations are not invitations to edit.

## Atomic claim procedure
Read the latest development ref and all three registry JSON files at the same immutable commit. Pick AVAILABLE task and role, ensure dependencies are satisfied and paths do not overlap active or legacy reservations. Construct a commit with that exact parent and all registry edits together. Update development ref using expected_sha=parent and force=false. On failure, discard candidate, reread and retry. Read back the ref and verify owner/lease before any code writes. Never force-push. Use UTC lease times (30 minutes), renew before expiry using the same compare-and-swap procedure. An expired lease is not proof the old branch is inactive: inspect its commits/PR and preserve work before reclaiming. Release only own role and file claims. Registry JSONs are shared transactional resources, not exclusive per-role files. Status/build/test reports are owned by integration unless explicitly transferred; other roles update task record via CAS. Use task branches and PRs; require actual CI checks. Existing legacy branches may have unregistered active developers, so inspect and coordinate before changing them.
