import tempfile
import unittest
from pathlib import Path
import xml.etree.ElementTree as ET

from configure_fcm import configure


class ConfigureFcmTest(unittest.TestCase):
    def test_valid_key_preserves_firebase_registration(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "values" / "aihc_firebase.xml"
            key = "AIzaSynthetic_test-key123"
            configure(key, target)
            root = ET.parse(target).getroot()
            self.assertEqual(root.tag, "resources")
            self.assertEqual({entry.attrib["name"]: entry.text for entry in root}, {
                "google_app_id": "1:859147327696:android:3e36adf5f63d620772e6d5",
                "gcm_defaultSenderId": "859147327696",
                "project_id": "aihc-81ac1",
                "google_api_key": key,
                "google_storage_bucket": "aihc-81ac1.appspot.com",
            })
            self.assertTrue(all(entry.attrib["translatable"] == "false" for entry in root))

    def test_invalid_key_cannot_overwrite_existing_resources(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "aihc_firebase.xml"
            original = b"<resources/>"
            for key in (None, "", " ", " abc", "abc ", "abc\n", "a b",
                        "abc\x00", "abc\x1f", "@string/other", "?attr/other",
                        "a&b", "a<b", "a\\b", "a\"b", "café", 123):
                with self.subTest(key=key):
                    target.write_bytes(original)
                    with self.assertRaises(ValueError):
                        configure(key, target)
                    self.assertEqual(target.read_bytes(), original)

    def test_invalid_key_does_not_create_output_directory(self):
        with tempfile.TemporaryDirectory() as tmp:
            target = Path(tmp) / "values" / "aihc_firebase.xml"
            with self.assertRaises(ValueError):
                configure("bad\nkey", target)
            self.assertFalse(target.parent.exists())


if __name__ == "__main__":
    unittest.main()
