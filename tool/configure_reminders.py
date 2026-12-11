"""Configure Android notification scheduling in the generated Flutter project."""
from pathlib import Path
from xml.etree import ElementTree as ET
from configure_health_connect import attr


def configure(root):
    app = root / "android/app"
    gradle = app / "build.gradle.kts"
    text = gradle.read_text()
    if "isCoreLibraryDesugaringEnabled = true" not in text:
        if "compileOptions {" not in text:
            raise RuntimeError("Missing compileOptions")
        text = text.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    if 'com.android.tools:desugar_jdk_libs:' not in text:
        text += '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    gradle.write_text(text)
    main = app / "src/main"
    manifest = main / "AndroidManifest.xml"
    tree = ET.parse(manifest)
    doc = tree.getroot()
    for name in ("android.permission.POST_NOTIFICATIONS", "android.permission.RECEIVE_BOOT_COMPLETED"):
        if not any(node.get(attr("name")) == name for node in doc.findall("uses-permission")):
            doc.insert(0, ET.Element("uses-permission", {attr("name"): name}))
    application = doc.find("application")
    if application is None:
        raise RuntimeError("Missing application")
    for suffix in ("ScheduledNotificationReceiver", "ScheduledNotificationBootReceiver"):
        name = "com.dexterous.flutterlocalnotifications." + suffix
        receiver = next((node for node in application.findall("receiver")
                         if node.get(attr("name")) == name), None)
        if receiver is None:
            receiver = ET.SubElement(application, "receiver", {attr("name"): name})
        receiver.set(attr("exported"), "false")
        if suffix.endswith("BootReceiver"):
            intent = receiver.find("intent-filter")
            if intent is None:
                intent = ET.SubElement(receiver, "intent-filter")
            for action in ("BOOT_COMPLETED", "MY_PACKAGE_REPLACED", "QUICKBOOT_POWERON"):
                full_name = "android.intent.action." + action
                if not any(node.get(attr("name")) == full_name
                           for node in receiver.findall("intent-filter/action")):
                    ET.SubElement(intent, "action", {attr("name"): full_name})
    tree.write(manifest, encoding="utf-8", xml_declaration=True)
    drawable = main / "res/drawable"
    drawable.mkdir(parents=True, exist_ok=True)
    (drawable / "ic_health_reminder.xml").write_text(
        '<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" '
        'android:height="24dp" android:viewportWidth="24" android:viewportHeight="24">'
        '<path android:fillColor="#FFFFFFFF" android:pathData="M12,21L10.5,19.6C5.2,14.8 2,11.9 2,8.3C2,5.3 4.4,3 7.4,3C9.1,3 10.8,3.8 12,5.2C13.2,3.8 14.9,3 16.6,3C19.6,3 22,5.3 22,8.3C22,11.9 18.8,14.8 13.5,19.6Z"/></vector>'
    )


if __name__ == "__main__":
    configure(Path.cwd())
