# Firebase emulator integration tests

These tests use the demo-aihealthcare project exclusively and refuse a non-loopback Firestore host. No production credentials, Firebase deployment, real patient data, or Gemini calls are needed. Test fixtures exist only in the emulator. The appointment suite invokes the actual callable handlers through their documented run method, using real Firestore emulator transactions; it does not verify HTTP callable authentication transport. Rules tests use the Firebase Rules Unit Testing SDK. The independent CI matrix runs each suite in its own emulator instance.

Run from the repository root with Node 22 and Java 21:

```sh
npm install --prefix emulator-tests
npm install --prefix functions
emulator-tests/node_modules/.bin/firebase emulators:exec --only firestore --project demo-aihealthcare --config firebase.json "node --test emulator-tests/rules.cjs"
emulator-tests/node_modules/.bin/firebase emulators:exec --only firestore --project demo-aihealthcare --config firebase.json "node --test emulator-tests/appointments.cjs"
```

Repository rules are not proof of deployed rules; compare and review the live configuration separately before enabling production features.
