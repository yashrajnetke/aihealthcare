"""Exercise the login UI of the built APK on a fresh Android emulator."""
import re
from pathlib import Path
import subprocess
import sys
import time
from xml.etree import ElementTree

PACKAGE = "com.diems.aih"
HIERARCHY_PATH = "/sdcard/window.xml"


class HierarchyDumpError(RuntimeError):
    """The device did not confirm creation of a new UI hierarchy."""


def adb(*args):
    return subprocess.check_output(["adb", *args], text=True, timeout=45).strip()


def read_fresh_hierarchy():
    # uiautomator can report ERROR while adb itself exits successfully.
    # Remove the previous dump so a failed refresh cannot pass a UI assertion.
    adb("shell", "rm", "-f", HIERARCHY_PATH)
    result = adb("shell", "uiautomator", "dump", HIERARCHY_PATH)
    success = re.compile(r"^UI hier(?:archy|chary) dumped to: " + re.escape(HIERARCHY_PATH) + r"$", re.M)
    if re.search(r"\berror\b", result, re.I) or not success.search(result):
        raise HierarchyDumpError("Android did not confirm a fresh UI hierarchy")
    return adb("exec-out", "cat", HIERARCHY_PATH)


def node_labels(node):
    return {line.strip() for name in ("text", "content-desc", "hint")
            for line in (node.get(name) or "").splitlines() if line.strip()}


def swipe_form(forward):
    sizes = re.findall(r"(\d+)x(\d+)", adb("shell", "wm", "size"))
    if not sizes:
        raise RuntimeError("Cannot determine emulator display size")
    width, height = map(int, sizes[-1])
    start, end = int(height * .75), int(height * .30)
    if not forward:
        start, end = end, start
    adb("shell", "input", "swipe", str(width // 2), str(start),
        str(width // 2), str(end), "350")


def wait_for_label(label, scroll=False):
    deadline = time.monotonic() + 90
    attempt = 0
    visible = set()
    while time.monotonic() < deadline:
        try:
            tree = ElementTree.fromstring(read_fresh_hierarchy())
            for node in tree.iter("node"):
                if node.get("package") != PACKAGE:
                    continue
                labels = node_labels(node)
                visible.update(labels)
                if label in labels:
                    return node
            if scroll:
                swipe_form((attempt // 3) % 2 == 0)
                attempt += 1
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired, ElementTree.ParseError, HierarchyDumpError):
            pass
        time.sleep(2)
    raise RuntimeError(f"Login UI did not display {label!r} within 90 seconds; observed labels: {sorted(visible)!r}")


def tap_label(label, scroll=False):
    node = wait_for_label(label, scroll=scroll)
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.attrib["bounds"]))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))


def main(apk):
    print(adb("install", "-r", apk), flush=True)
    component = adb("shell", "cmd", "package", "resolve-activity", "--brief", PACKAGE).splitlines()[-1]
    if not component.startswith(PACKAGE + "/"):
        raise RuntimeError(f"Launcher missing for {PACKAGE}")
    print(adb("shell", "am", "start", "-W", "-n", component), flush=True)
    tap_label("Sign in", scroll=True)
    wait_for_label("Enter a valid email and password if required.", scroll=True)
    tap_label("Forgot password?", scroll=True)
    wait_for_label("Reset password")
    tap_label("Send reset link", scroll=True)
    wait_for_label("Enter a valid email and password if required.", scroll=True)
    tap_label("Return to sign in", scroll=True)
    tap_label("Create account", scroll=True)
    wait_for_label("Create your account")
    wait_for_label("Confirm password", scroll=True)
    tap_label("Register", scroll=True)
    wait_for_label("Enter a valid email and password if required.", scroll=True)
    wait_for_label("Continue with Google", scroll=True)
    adb("shell", "input", "keyevent", "4")
    wait_for_label("Sign in", scroll=True)
    wait_for_label("Continue with Google", scroll=True)
    print("Installed APK exercised sign-in, reset and registration navigation on the emulator.")


def collect_diagnostics():
    # Fresh emulator only; this script never submits real user credentials.
    folder = Path("smoke-diagnostics")
    folder.mkdir(exist_ok=True)
    try:
        screenshot = subprocess.check_output(["adb", "exec-out", "screencap", "-p"], timeout=15)
        (folder / "failure.png").write_bytes(screenshot)
    except (OSError, subprocess.SubprocessError):
        pass
    try:
        (folder / "window.xml").write_text(read_fresh_hierarchy(), encoding="utf-8")
    except (OSError, subprocess.SubprocessError, HierarchyDumpError):
        pass


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except Exception:
        collect_diagnostics()
        raise
