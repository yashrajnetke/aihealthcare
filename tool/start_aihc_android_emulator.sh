#!/usr/bin/env bash
set -euo pipefail

ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/aihc-sdk/android-sdk}}"
AVD_NAME="${AIHC_AVD_NAME:-AIHC_API_35}"
SYSTEM_IMAGE="system-images;android-35;google_apis;x86_64"
export ANDROID_HOME ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"

if [[ ! -x "$ANDROID_HOME/emulator/emulator" ]]; then
  echo "Android Emulator is not installed. Run tool/setup_aihc_environment.sh first." >&2
  exit 1
fi
if [[ ! -c /dev/kvm ]]; then
  echo "No /dev/kvm device is exposed to this environment; accelerated Android emulation is unavailable here." >&2
  echo "Use the Android emulator GitHub Actions job or connect a physical Android device." >&2
  exit 2
fi
if ! "$ANDROID_HOME/emulator/emulator" -accel-check 2>&1 | grep -qi 'usable'; then
  echo "Android Emulator cannot use KVM acceleration in this environment." >&2
  exit 2
fi

if ! "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" list avd | grep -q "Name: $AVD_NAME"; then
  printf 'no\n' | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd \
    --force --name "$AVD_NAME" --package "$SYSTEM_IMAGE" --device pixel_6
fi

"$ANDROID_HOME/emulator/emulator" -avd "$AVD_NAME" -accel on -no-window -no-audio -no-boot-anim &
emulator_pid=$!
trap 'kill "$emulator_pid" 2>/dev/null || true' EXIT
timeout 240 adb wait-for-device
for _ in $(seq 1 120); do
  if [[ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]]; then
    echo "Android emulator $AVD_NAME booted with KVM acceleration."
    echo "Keep this terminal open; use another terminal to install and test both apps."
    wait "$emulator_pid"
    exit $?
  fi
  sleep 2
done
echo "Android emulator did not finish booting within 240 seconds." >&2
exit 1
