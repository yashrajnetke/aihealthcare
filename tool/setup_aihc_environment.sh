#!/usr/bin/env bash
# Bootstrap the persistent AIHC Codespaces/devcontainer toolchain.
# Run from any directory in the repository; requires the configured Ubuntu 24.04 devcontainer.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AIHC_SDK_ROOT="${AIHC_SDK_ROOT:-/opt/aihc-sdk}"
ANDROID_HOME="${ANDROID_HOME:-$AIHC_SDK_ROOT/android-sdk}"
ANDROID_SDK_ROOT="$ANDROID_HOME"
FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.3}"
ANDROID_CMDLINE_TOOLS_REVISION="${ANDROID_CMDLINE_TOOLS_REVISION:-12266719}"
PUB_CACHE="${PUB_CACHE:-/workspaces/.cache/aihc/pub}"
GRADLE_USER_HOME="${GRADLE_USER_HOME:-/workspaces/.cache/aihc/gradle}"
NPM_CONFIG_CACHE="${NPM_CONFIG_CACHE:-/workspaces/.cache/aihc/npm}"
NPM_CONFIG_PREFIX="${NPM_CONFIG_PREFIX:-/workspaces/.cache/aihc/npm-global}"
export AIHC_SDK_ROOT ANDROID_HOME ANDROID_SDK_ROOT PUB_CACHE GRADLE_USER_HOME NPM_CONFIG_CACHE NPM_CONFIG_PREFIX
export PATH="$AIHC_SDK_ROOT/flutter/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/emulator:$NPM_CONFIG_PREFIX/bin:$PATH"

if [[ "$(uname -s)" != Linux || "$(uname -m)" != x86_64 ]]; then
  echo "AIHC devcontainer setup requires x86_64 Linux; use the configured Codespaces devcontainer." >&2
  exit 2
fi
if [[ ! -r /etc/os-release ]] || ! grep -q 'Ubuntu 24.04' /etc/os-release; then
  echo "Expected Ubuntu 24.04 devcontainer. The current host is not modified." >&2
  exit 2
fi

for tool in curl tar unzip java node npm; do
  command -v "$tool" >/dev/null || { echo "Missing prerequisite: $tool" >&2; exit 1; }
done
[[ "$(java -version 2>&1 | head -1)" == *'17.'* ]] || { echo "JDK 17 must be the default Java runtime." >&2; exit 1; }
[[ -x "${JAVA_HOME_21:-/usr/lib/jvm/java-21-openjdk-amd64}/bin/java" ]] || { echo "JDK 21 is required for Firebase emulator execution." >&2; exit 1; }
[[ "$(node -p 'process.versions.node.split(".")[0]')" == 22 ]] || { echo "Node.js 22 is required." >&2; exit 1; }

mkdir -p "$AIHC_SDK_ROOT" "$ANDROID_HOME" "$PUB_CACHE" "$GRADLE_USER_HOME" "$NPM_CONFIG_CACHE"

if [[ ! -x "$AIHC_SDK_ROOT/flutter/bin/flutter" ]]; then
  archive="/tmp/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  curl --fail --location --retry 3 --output "$archive" \
    "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
  tar -xJf "$archive" -C "$AIHC_SDK_ROOT"
  rm -f "$archive"
fi

SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
if [[ ! -x "$SDKMANAGER" ]]; then
  archive="/tmp/android-commandlinetools-linux-${ANDROID_CMDLINE_TOOLS_REVISION}.zip"
  temp_dir="$(mktemp -d)"
  curl --fail --location --retry 3 --output "$archive" \
    "https://dl.google.com/android/repository/commandlinetools-linux_${ANDROID_CMDLINE_TOOLS_REVISION}_latest.zip"
  unzip -q "$archive" -d "$temp_dir"
  mkdir -p "$ANDROID_HOME/cmdline-tools"
  mv "$temp_dir/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
  rm -rf "$temp_dir" "$archive"
fi

set +o pipefail
yes | "$SDKMANAGER" --licenses >/dev/null
set -o pipefail
"$SDKMANAGER" --install \
  "platform-tools" \
  "platforms;android-36" \
  "build-tools;36.0.0" \
  "emulator" \
  "system-images;android-35;google_apis;x86_64"

flutter config --android-sdk "$ANDROID_HOME"
flutter precache --android
flutter doctor --android-licenses
flutter doctor -v

# Keep Gradle, Dart/Flutter packages, and npm downloads across Codespaces restarts.
if ! grep -q '# AIHC persistent toolchain PATH' "$HOME/.bashrc" 2>/dev/null; then
  cat >> "$HOME/.bashrc" <<'PROFILE'

# AIHC persistent toolchain PATH
export AIHC_SDK_ROOT=/opt/aihc-sdk
export ANDROID_HOME=/opt/aihc-sdk/android-sdk
export ANDROID_SDK_ROOT=/opt/aihc-sdk/android-sdk
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export JAVA_HOME_17=/usr/lib/jvm/java-17-openjdk-amd64
export JAVA_HOME_21=/usr/lib/jvm/java-21-openjdk-amd64
export PUB_CACHE=/workspaces/.cache/aihc/pub
export GRADLE_USER_HOME=/workspaces/.cache/aihc/gradle
export NPM_CONFIG_CACHE=/workspaces/.cache/aihc/npm
export NPM_CONFIG_PREFIX=/workspaces/.cache/aihc/npm-global
export PATH=/opt/aihc-sdk/flutter/bin:/opt/aihc-sdk/android-sdk/platform-tools:/opt/aihc-sdk/android-sdk/cmdline-tools/latest/bin:/opt/aihc-sdk/android-sdk/emulator:/workspaces/.cache/aihc/npm-global/bin:/usr/lib/jvm/java-17-openjdk-amd64/bin:$PATH
PROFILE
fi

npm install --prefix "$ROOT/emulator-tests" --no-audit --no-fund
npm install --prefix "$ROOT/functions" --no-audit --no-fund
npm install --global --no-audit --no-fund firebase-tools@14.12.0
firebase --version

cd "$ROOT"
flutter pub get
cd "$ROOT/master_app"
flutter pub get

echo "AIHC toolchain bootstrap completed. Run tool/validate_aihc_development.sh for analysis, tests, and both APK builds."
