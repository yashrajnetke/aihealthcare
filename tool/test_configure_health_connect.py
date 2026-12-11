import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree as ET
from configure_health_connect import configure, attr


class HealthConfigTest(unittest.TestCase):
    def test_invalid_manifest_leaves_generated_sources_unchanged(self):
        for content, error in [(None, FileNotFoundError),
                               ("<manifest>", ET.ParseError),
                               ("<manifest/>", RuntimeError)]:
            with self.subTest(content=content), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                main = root / "android/app/src/main"
                activity = main / "kotlin/com/diems/aihealthcare/MainActivity.kt"
                activity.parent.mkdir(parents=True)
                original = "package com.diems.aihealthcare\nimport io.flutter.embedding.android.FlutterActivity\nclass MainActivity: FlutterActivity()\n"
                activity.write_text(original)
                manifest = main / "AndroidManifest.xml"
                if content is not None:
                    manifest.write_text(content)
                with self.assertRaises(error):
                    configure(root)
                self.assertEqual(activity.read_text(), original)
                self.assertFalse(activity.with_name("HealthPrivacyActivity.kt").exists())
                if content is not None:
                    self.assertEqual(manifest.read_text(), content)
                else:
                    self.assertFalse(manifest.exists())

    def test_read_only_configuration_is_idempotent(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            main = root / "android/app/src/main"
            activity = main / "kotlin/com/diems/aihealthcare/MainActivity.kt"
            activity.parent.mkdir(parents=True)
            activity.write_text("package com.diems.aihealthcare\nimport io.flutter.embedding.android.FlutterActivity\nclass MainActivity: FlutterActivity()\n")
            manifest = main / "AndroidManifest.xml"
            manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><uses-permission android:name="android.permission.INTERNET"/><application><activity android:name=".MainActivity"/></application><queries/></manifest>')
            configure(root)
            configure(root)
            doc = ET.parse(manifest).getroot()
            permissions = [p.get(attr("name")) for p in doc.findall("uses-permission")]
            self.assertCountEqual(permissions, [
                "android.permission.INTERNET",
                "android.permission.health.READ_STEPS",
                "android.permission.health.READ_HEART_RATE",
                "android.permission.ACTIVITY_RECOGNITION",
                "android.permission.ACCESS_COARSE_LOCATION",
                "android.permission.ACCESS_FINE_LOCATION",
            ])
            self.assertIn("FlutterFragmentActivity", activity.read_text())
            self.assertTrue(activity.with_name("HealthPrivacyActivity.kt").exists())
            aliases = doc.findall("application/activity-alias")
            self.assertEqual(len(aliases), 1)
            self.assertEqual(aliases[0].get(attr("targetActivity")),
                             "com.diems.aihealthcare.HealthPrivacyActivity")
            self.assertEqual(aliases[0].get(attr("permission")),
                             "android.permission.START_VIEW_PERMISSION_USAGE")
            self.assertEqual(len(doc.findall("queries/package")), 1)


if __name__ == "__main__":
    unittest.main()
