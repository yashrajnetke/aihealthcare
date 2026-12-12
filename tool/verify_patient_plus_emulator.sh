#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
FIREBASE="$ROOT/emulator-tests/node_modules/.bin/firebase"
NODE_MODULES="$ROOT/functions/node_modules"

[[ -x "$FIREBASE" ]] || { echo "Firebase CLI dependencies missing; run tool/setup_aihc_environment.sh." >&2; exit 1; }
[[ -d "$NODE_MODULES" ]] || { echo "Functions dependencies missing; run tool/setup_aihc_environment.sh." >&2; exit 1; }
[[ -z "${FIRESTORE_EMULATOR_HOST:-}" && -z "${FIREBASE_AUTH_EMULATOR_HOST:-}" ]] || {
  echo "Unset externally supplied emulator host variables; this check starts its own local emulators." >&2
  exit 1
}

ENV_FILE="$ROOT/functions/.env.demo-aihealthcare"
SECRET_FILE="$ROOT/functions/.secret.local"
if [[ -e "$ENV_FILE" || -e "$SECRET_FILE" ]]; then
  echo "Refusing to overwrite existing Functions emulator environment files." >&2
  exit 1
fi
umask 077
printf '%s\n' 'GEMINI_MODEL=emulator-disabled' > "$ENV_FILE"
printf '%s\n' 'GEMINI_API_KEY=synthetic-emulator-only' > "$SECRET_FILE"
cleanup() { rm -f "$ENV_FILE" "$SECRET_FILE"; }
trap cleanup EXIT

JAVA_HOME="${JAVA_HOME_21:-/usr/lib/jvm/java-21-openjdk-amd64}"
export JAVA_HOME PATH="$JAVA_HOME/bin:$PATH"
java -version
export GCLOUD_PROJECT=demo-aihealthcare
export CI=true
"$FIREBASE" emulators:exec \
  --only auth,firestore,functions \
  --project demo-aihealthcare \
  --config firebase.plus-dev.json \
  "node --test --test-concurrency=1 emulator-tests/plus-developer.cjs emulator-tests/patient-callable-transport.cjs"
