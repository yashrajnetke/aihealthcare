# Production development status

- Existing Firebase project: aihc-81ac1; package com.diems.aih.
- Firebase dependencies and email authentication service committed. Auth gate and login UI implemented but not yet wired into main entry point or tested.
- Firebase API key build injection still required; do not publish credentials in repository. Existing Firestore schema and deployed rules must be reviewed before data writes.
- Latest verified successful APK is an offline prototype; newer builds pending. Do not present as production-ready.
- Next: wire auth gate, logout, update widget tests, configure build input, verify live login on device. Then implement real donor and emergency features with consent and security.
