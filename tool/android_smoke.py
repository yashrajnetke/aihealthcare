"""Exercise the login UI of the built APK on a fresh Android emulator."""
import re
import subprocess
import sys
import time
from xml.etree import ElementTree

PACKAGE = "com.diems.aih"


def adb(*args):
    return subprocess.check_output(["adb", *args], text=True, timeout=45).strip()


def wait_for_label(label):
    deadline = time.monotonic() + 90
    while time.monotonic() < deadline:
        try:
            adb("shell", "uiautomator", "dump", "/sdcard/window.xml")
            tree = ElementTree.fromstring(adb("exec-out", "cat", "/sdcard/window.xml"))
            for node in tree.iter("node"):
                if node.get("package") != PACKAGE:
                    continue
                if label in (node.get("text"), node.get("content-desc")):
                    return node
        except (subprocess.CalledProcessError, ElementTree.ParseError):
            pass
        time.sleep(2)
    raise RuntimeError(f"Login UI did not display {label!r} within 90 seconds")


def tap_label(label):
    node = wait_for_label(label)
    x1, y1, x2, y2 = map(int, re.findall(r"\d+", node.attrib["bounds"]))
    adb("shell", "input", "tap", str((x1 + x2) // 2), str((y1 + y2) // 2))


def main(apk):
    print(adb("install", "-r", apk), flush=True)
    component = adb("shell", "cmd", "package", "resolve-activity", "--brief", PACKAGE).splitlines()[-1]
    if not component.startswith(PACKAGE + "/"):
        raise RuntimeError(f"Launcher missing for {PACKAGE}")
    print(adb("shell", "am", "start", "-W", "-n", component), flush=True)
    tap_label("Sign in")
    wait_for_label("Enter a valid email and password if required.")
    tap_label("Forgot password?")
    wait_for_label("Reset password")
    tap_label("Send reset link")
    wait_for_label("Enter a valid email and password if required.")
    tap_label("Return to sign in")
    tap_label("Create account")
    wait_for_label("Create your account")
    wait_for_label("Confirm password")
    adb("shell", "input", "keyevent", "4")
    wait_for_label("Sign in")
    print("Installed APK exercised sign-in, reset and registration navigation on the emulator.")


if __name__ == "__main__":
    main(sys.argv[1])
