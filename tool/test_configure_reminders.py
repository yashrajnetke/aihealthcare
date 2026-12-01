import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree as ET
from configure_health_connect import attr
from configure_reminders import configure


class ReminderConfigTest(unittest.TestCase):
    def test_idempotent_configuration_without_exact_alarm_permission(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            app = root / "android/app"
            main = app / "src/main"
            main.mkdir(parents=True)
            gradle = app / "build.gradle.kts"
            gradle.write_text("android {\n    compileOptions {\n    }\n}\n")
            manifest = main / "AndroidManifest.xml"
            manifest.write_text('<manifest xmlns:android="http://schemas.android.com/apk/res/android"><application/></manifest>')
            configure(root)
            configure(root)
            doc = ET.parse(manifest).getroot()
            self.assertCountEqual([node.get(attr("name")) for node in doc.findall("uses-permission")],
                                  ["android.permission.POST_NOTIFICATIONS", "android.permission.RECEIVE_BOOT_COMPLETED"])
            receivers = doc.findall("application/receiver")
            self.assertEqual(len(receivers), 2)
            self.assertTrue(all(receiver.get(attr("exported")) == "false" for receiver in receivers))
            self.assertEqual(gradle.read_text().count("isCoreLibraryDesugaringEnabled"), 1)
            self.assertEqual(gradle.read_text().count("desugar_jdk_libs"), 1)
            self.assertTrue((main / "res/drawable/ic_health_reminder.xml").exists())


if __name__ == "__main__":
    unittest.main()
