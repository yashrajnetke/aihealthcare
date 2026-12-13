"""Apply AIHC branding after flutter create regenerates Android resources."""
import argparse
import re
from pathlib import Path
import xml.etree.ElementTree as ET

ANDROID = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID)

def attr(name):
    return "{" + ANDROID + "}" + name

def contours(source, name):
    block = re.search(r"static const " + name + r" = \[(.*?)\];", source, re.S)
    if block is None:
        raise ValueError("Missing logo contour: " + name)
    shapes = re.findall(r"'([0-9., ]+)'", block.group(1))
    if not shapes:
        raise ValueError("Empty logo contour: " + name)
    return " ".join("M " + " L ".join(s.split()) + " Z" for s in shapes)

def brand_color(source, name):
    match = re.search(r"static const " + name + r" = Color\(0xff([0-9a-fA-F]{6})\);", source)
    if match is None:
        raise ValueError("Missing brand color: " + name)
    return "#" + match.group(1).upper()

def apply(root):
    source = (root / "lib/aihc_brand.dart").read_text(encoding="utf-8")
    resources = root / "android/app/src/main/res/drawable"
    resources.mkdir(parents=True, exist_ok=True)
    vector = ET.Element("vector", {
        attr("width"): "108dp", attr("height"): "108dp",
        attr("viewportWidth"): "100", attr("viewportHeight"): "100",
    })
    # Keep the artwork within a safe area for Android's launcher/splash masks.
    group = ET.SubElement(vector, "group", {
        attr("pivotX"): "50", attr("pivotY"): "50",
        attr("scaleX"): "0.72", attr("scaleY"): "0.72",
    })
    for color, data in [
        (brand_color(source, "pink"), "M50,0 A50,50 0,1 1,50,100 A50,50 0,1 1,50,0 Z"),
        (brand_color(source, "cream"), contours(source, "hand")),
        ("#FFFFFF", contours(source, "lettering")),
    ]:
        ET.SubElement(group, "path", {
            attr("fillColor"): color, attr("pathData"): data,
            attr("fillType"): "evenOdd",
        })
    ET.indent(vector)
    ET.ElementTree(vector).write(resources / "aihc_launcher.xml",
                                 encoding="utf-8", xml_declaration=True)

    # Preserve formatting and all other manifest settings (including permissions).
    manifest = root / "android/app/src/main/AndroidManifest.xml"
    original = manifest.read_text(encoding="utf-8")
    match = re.search(r"<application\b[^>]*>", original, re.S)
    if not match:
        raise ValueError("No Android application element")
    tag, count = re.subn(r'android:icon="[^"]+"',
                        'android:icon="@drawable/aihc_launcher"', match.group())
    if count != 1:
        raise ValueError("Expected exactly one launcher icon declaration")
    tag = re.sub(r'android:roundIcon="[^"]+"',
                 'android:roundIcon="@drawable/aihc_launcher"', tag)
    manifest.write_text(original[:match.start()] + tag + original[match.end():],
                        encoding="utf-8")
    print("AIHC vector launcher icon configured for", root)

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("app_root", type=Path)
    apply(parser.parse_args().app_root)
