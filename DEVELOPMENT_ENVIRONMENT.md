# AIHC Development environment

The inspected Codex host runs Ubuntu 24.04.5 ARM64 userspace on an Android kernel. `apt-get` exists and successfully started downloading Ubuntu package indexes. The earlier claim that no package manager exists was incorrect. Node 22.23.2, npm 10.9.8, Git 2.43.0, and Python 3.12.3 were verified locally. Java, Flutter and Android SDK were absent at inspection. Free disk was 2.5 GB; `/dev/kvm` was absent. Full toolchain installation and fresh Codex-session persistence remain unverified.

Use the repository's persistent Codespaces devcontainer for development:

1. Open `yashrajnetke/aihealthcare` at `codex/aihc-development-environment` (PR #125; configuration is not yet merged) in GitHub.
2. Choose **Code → Codespaces → Create codespace**. GitHub builds `.devcontainer/Dockerfile` and runs `tool/setup_aihc_environment.sh` once when the container is created.
3. In a new Codespaces terminal, verify the installed environment with:
   ```sh
   flutter --version
   dart --version
   java -version
   node --version
   firebase --version
   flutter doctor -v
   ```
   JDK 17 is the default for Android builds; JDK 21 is installed for Firebase Emulator Suite runs. The SDK is under `/opt/aihc-sdk` and must be restored on container rebuild; pub, Gradle, and npm caches are configured under `/workspaces`. This devcontainer has not yet been built or verified in a Codespace. PATH and SDK environment variables are set in both the devcontainer configuration and shell profile.
4. Run `bash tool/validate_aihc_development.sh` for both apps' dependency resolution, analysis, tests, and debug APK builds.
5. Run `bash tool/verify_patient_plus_emulator.sh` to check synthetic patient-to-Plus callable communication with local Auth, Firestore, and Functions emulators. It uses only `demo-aihealthcare`, refuses external emulator host variables, and removes its temporary synthetic Functions environment files when done. It never deploys.
6. Run `bash tool/start_aihc_android_emulator.sh` only where `/dev/kvm` is exposed and passes `emulator -accel-check`. It creates/boots an Android 35 x86_64 Google APIs AVD. If KVM is unavailable, use the PR's hosted Android emulator installation job or a physical device instead.

The emulator launcher checks `/dev/kvm` and the emulator acceleration check before starting. Do not try software-only Android emulation on constrained hosts. GitHub Actions remains the verified fallback for Android emulator installation tests.

## Current Codex host verification

The current session host does not meet the devcontainer's Ubuntu 24.04 x86_64 prerequisites. The bootstrap intentionally exits before changing it. No installed-version claim is made for this host. After creating/rebuilding a Codespace, open a new terminal/session there and run the verification commands above; this chat cannot provision a Codespace or attach a new Codex session to one.

The application debug builds and synthetic Firebase tests are development validation only. Do not add production credentials, deploy Firebase resources, or use real patient records for these checks.
