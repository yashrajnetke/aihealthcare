"""Generate the Android resources used by Firebase before the Flutter engine starts."""
import os
import re
from pathlib import Path
import xml.etree.ElementTree as ET

def configure(key, target):
    # Reject whitespace, XML controls and Android resource references before writing.
    if not isinstance(key, str) or not re.fullmatch(r"[A-Za-z0-9_-]+", key):
        raise ValueError("Missing or malformed Firebase Android API key")
    root = ET.Element("resources")
    for name, text in {
        "google_app_id": "1:859147327696:android:3e36adf5f63d620772e6d5",
        "gcm_defaultSenderId": "859147327696",
        "project_id": "aihc-81ac1",
        "google_api_key": key,
        "google_storage_bucket": "aihc-81ac1.appspot.com",
    }.items():
        ET.SubElement(root, "string", name=name, translatable="false").text = text
    target.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(root).write(target, encoding="utf-8", xml_declaration=True)

if __name__ == "__main__":
    configure(os.environ.get("FIREBASE_API_KEY"), Path("android/app/src/main/res/values/aihc_firebase.xml"))
