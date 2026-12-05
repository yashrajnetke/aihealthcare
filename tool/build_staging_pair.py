"""Build isolated debug APKs for both apps from one clean source revision."""

import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

PRODUCTION_PROJECT = "aihc-81ac1"
PACKAGES = ("com.diems.aih.staging", "com.diems.aihplus.staging")


def staging_inputs(config, expected_project):
    """Return per-app build defines only after validating the whole pair."""
    project = config["project_info"]
    project_id = project["project_id"]
    sender = project["project_number"]
    if (project_id != expected_project or project_id == PRODUCTION_PROJECT
            or not re.fullmatch(r"[a-z][a-z0-9-]{4,28}[a-z0-9]", project_id)
            or project_id.startswith("demo-")
            or not re.fullmatch(r"[0-9]+", sender)):
        raise ValueError("Expected a separate, matching Firebase staging project")

    result = []
    for package in PACKAGES:
        clients = [row for row in config["client"] if row["client_info"]
                   .get("android_client_info", {}).get("package_name") == package]
        if len(clients) != 1:
            raise ValueError(f"Exactly one staging registration required: {package}")
        app_id = clients[0]["client_info"]["mobilesdk_app_id"]
        key = clients[0]["api_key"][0]["current_key"]
        if not re.fullmatch(r"1:" + sender + r":android:[a-fA-F0-9]+", app_id) or not key.strip():
            raise ValueError(f"Invalid Firebase Android registration: {package}")
        result.append({
            "AIHC_STAGING": "true", "AIHC_STAGING_PROJECT_ID": project_id,
            "AIHC_STAGING_SENDER_ID": sender, "AIHC_STAGING_APP_ID": app_id,
            "AIHC_STAGING_API_KEY": key,
        })
    if result[0]["AIHC_STAGING_APP_ID"] == result[1]["AIHC_STAGING_APP_ID"]:
        raise ValueError("Patient and staff require distinct Firebase app registrations")
    return result


def build(root, out, defines, package, name, label, patient):
    def run(*args):
        # A staging client config is public metadata, but avoid printing build defines.
        if subprocess.run(args, cwd=root, check=False).returncode:
            raise RuntimeError(f"{name} build command failed: {args[0]} {args[1]}")

    run("flutter", "create", "--platforms=android", "--org", "com.diems",
        "--project-name", name, ".")
    gradle = root / "android/app/build.gradle.kts"
    text = gradle.read_text()
    text, matches = re.subn(r'applicationId\s*=\s*"[^"]+"',
                            f'applicationId = "{package}"', text)
    if matches != 1:
        raise RuntimeError(f"Could not isolate the {name} Android application ID")
    if patient:
        text, matches = re.subn(r"minSdk\s*=\s*flutter.minSdkVersion", "minSdk = 26", text)
        if matches != 1:
            raise RuntimeError("Could not configure patient Android minSdk")
    gradle.write_text(text)

    manifest = root / "android/app/src/main/AndroidManifest.xml"
    text, matches = re.subn(r'android:label="[^"]+"',
                            f'android:label="{label}"', manifest.read_text(), count=1)
    if matches != 1:
        raise RuntimeError(f"Could not label {name} staging APK")
    text = text.replace("<application", '<uses-permission android:name="android.permission.INTERNET" />\n    <application', 1)
    manifest.write_text(text)
    if patient:
        run("python3", "tool/configure_health_connect.py")
        run("python3", "tool/configure_reminders.py")
    run("flutter", "pub", "get")
    run("flutter", "build", "apk", "--debug",
        *(f"--dart-define={key}={value}" for key, value in defines.items()))
    shutil.copyfile(root / "build/app/outputs/flutter-apk/app-debug.apk", out)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True)
    parser.add_argument("--config", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True, help="New artifact directory")
    args = parser.parse_args()
    try:
        defines = staging_inputs(json.loads(args.config.read_text()), args.project)
    except (KeyError, TypeError, ValueError, IndexError) as exc:
        parser.error(f"Invalid staging client configuration: {exc}")
    if args.out.exists():
        parser.error("Output directory already exists")
    root = Path(__file__).resolve().parents[1]
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=root, text=True).strip()
    with tempfile.TemporaryDirectory(prefix="aihc-staging-") as temp:
        checkout = Path(temp) / "source"
        subprocess.run(["git", "clone", "--quiet", "--no-local", str(root), str(checkout)], check=True)
        subprocess.run(["git", "checkout", "--quiet", "--detach", revision], cwd=checkout, check=True)
        patient, staff = Path(temp) / "AIHealthCare-Staging.apk", Path(temp) / "AIHealthCarePlus-Staging.apk"
        build(checkout, patient, defines[0], PACKAGES[0], "aihealthcare", "AI Health Care Staging", True)
        build(checkout / "master_app", staff, defines[1], PACKAGES[1], "aihplus", "AI Health Care Plus Staging", False)
        args.out.mkdir(parents=True)
        for apk in (patient, staff):
            shutil.copyfile(apk, args.out / apk.name)
        (args.out / "build-info.json").write_text(json.dumps({
            "revision": revision, "project": args.project, "packages": PACKAGES,
        }, indent=2) + "\n")


if __name__ == "__main__":
    main()
