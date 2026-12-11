"""Configure the Android project after flutter create; no production data access."""
from pathlib import Path
import re
from xml.etree import ElementTree as ET

ANDROID = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID)


def attr(name):
    return "{" + ANDROID + "}" + name


def configure(root):
    main = root / "android/app/src/main"
    files = list(main.rglob("MainActivity.kt"))
    if len(files) != 1:
        raise RuntimeError("Expected one generated Kotlin MainActivity")
    activity = files[0]
    code = activity.read_text()
    package = re.search(r"^package\s+([\w.]+)", code, re.M)
    if package is None:
        raise RuntimeError("Missing MainActivity package")
    package = package.group(1)
    code = re.sub(r"\bFlutterActivity\b", "FlutterFragmentActivity", code)
    if "FlutterFragmentActivity" not in code:
        raise RuntimeError("Cannot configure MainActivity")
    # Validate the manifest before mutating any generated source.
    manifest = main / "AndroidManifest.xml"
    tree = ET.parse(manifest)
    doc = tree.getroot()
    app = doc.find("application")
    if app is None:
        raise RuntimeError("Missing application")
    activity.write_text(code)
    rationale = activity.with_name("HealthPrivacyActivity.kt")
    rationale.write_text(f"""package {package}

import android.app.Activity
import android.os.Bundle
import android.widget.ScrollView
import android.widget.TextView

class HealthPrivacyActivity : Activity() {{
    override fun onCreate(savedInstanceState: Bundle?) {{
        super.onCreate(savedInstanceState)
        title = "Health tracker privacy"
        val text = TextView(this).apply {{
            textSize = 17f
            setPadding(32, 32, 32, 32)
            text = "AI Health Care reads step counts and heart rate only when you explicitly request them. Readings are displayed on your device and are not stored or uploaded to Firebase or sent to the AI assistant. The app requests no Health Connect write or background-read permissions. You can revoke access in Android Health Connect settings. Data may include manually entered values. This is not a medical monitoring service."
        }}
        setContentView(ScrollView(this).apply {{ addView(text) }})
    }}
}}
""")
    for name in ("android.permission.health.READ_STEPS",
                 "android.permission.health.READ_HEART_RATE",
                 "android.permission.ACTIVITY_RECOGNITION",
                 "android.permission.ACCESS_COARSE_LOCATION",
                 "android.permission.ACCESS_FINE_LOCATION"):
        if not any(p.get(attr("name")) == name for p in doc.findall("uses-permission")):
            doc.insert(0, ET.Element("uses-permission", {attr("name"): name}))
    queries = doc.find("queries")
    if queries is None:
        queries = ET.SubElement(doc, "queries")
    if not any(p.get(attr("name")) == "com.google.android.apps.healthdata"
               for p in queries.findall("package")):
        ET.SubElement(queries, "package", {attr("name"): "com.google.android.apps.healthdata"})
    name = package + ".HealthPrivacyActivity"
    if not any(a.get(attr("name")) == name for a in app.findall("activity")):
        privacy = ET.SubElement(app, "activity", {
            attr("name"): name, attr("exported"): "true",
            attr("label"): "Health tracker privacy",
        })
        intent = ET.SubElement(privacy, "intent-filter")
        ET.SubElement(intent, "action", {attr("name"): "androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"})
    alias_name = package + ".ViewHealthPermissionUsage"
    if not any(a.get(attr("name")) == alias_name for a in app.findall("activity-alias")):
        alias = ET.SubElement(app, "activity-alias", {
            attr("name"): alias_name, attr("targetActivity"): name,
            attr("exported"): "true",
            attr("permission"): "android.permission.START_VIEW_PERMISSION_USAGE",
        })
        intent = ET.SubElement(alias, "intent-filter")
        ET.SubElement(intent, "action", {attr("name"): "android.intent.action.VIEW_PERMISSION_USAGE"})
        ET.SubElement(intent, "category", {attr("name"): "android.intent.category.HEALTH_PERMISSIONS"})
    tree.write(manifest, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    configure(Path.cwd())
