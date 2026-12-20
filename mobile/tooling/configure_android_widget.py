from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ANDROID = "{http://schemas.android.com/apk/res/android}"
manifest_path = ROOT / "android/app/src/main/AndroidManifest.xml"
strings_path = ROOT / "android/app/src/main/res/values/strings.xml"

tree = ET.parse(manifest_path)
manifest = tree.getroot()

for permission in (
    "android.permission.ACTIVITY_RECOGNITION",
    "android.permission.health.READ_STEPS",
):
    if not any(node.attrib.get(ANDROID + "name") == permission for node in manifest.findall("uses-permission")):
        ET.SubElement(manifest, "uses-permission", {ANDROID + "name": permission})

queries = manifest.find("queries")
if queries is None:
    queries = ET.Element("queries")
    app_node = manifest.find("application")
    insert_at = list(manifest).index(app_node) if app_node is not None else len(manifest)
    manifest.insert(insert_at, queries)
if not any(node.tag == "package" and node.attrib.get(ANDROID + "name") == "com.google.android.apps.healthdata" for node in queries):
    ET.SubElement(queries, "package", {ANDROID + "name": "com.google.android.apps.healthdata"})

application = manifest.find("application")
if application is None:
    raise SystemExit("AndroidManifest.xml has no <application> element")

receiver = next((node for node in application.findall("receiver") if node.attrib.get(ANDROID + "name") == ".DaylineStepsWidgetProvider"), None)
if receiver is None:
    receiver = ET.SubElement(application, "receiver", {
        ANDROID + "name": ".DaylineStepsWidgetProvider",
        ANDROID + "label": "Dayline — шаги",
        ANDROID + "exported": "true",
    })
intent_filter = receiver.find("intent-filter")
if intent_filter is None:
    intent_filter = ET.SubElement(receiver, "intent-filter")
if not any(node.attrib.get(ANDROID + "name") == "android.appwidget.action.APPWIDGET_UPDATE" for node in intent_filter.findall("action")):
    ET.SubElement(intent_filter, "action", {ANDROID + "name": "android.appwidget.action.APPWIDGET_UPDATE"})
metadata = next((node for node in receiver.findall("meta-data") if node.attrib.get(ANDROID + "name") == "android.appwidget.provider"), None)
if metadata is None:
    ET.SubElement(receiver, "meta-data", {
        ANDROID + "name": "android.appwidget.provider",
        ANDROID + "resource": "@xml/dayline_steps_widget_info",
    })

ET.indent(tree, space="    ")
tree.write(manifest_path, encoding="utf-8", xml_declaration=True)

strings_path.parent.mkdir(parents=True, exist_ok=True)
if strings_path.exists():
    strings_tree = ET.parse(strings_path)
    strings_root = strings_tree.getroot()
else:
    strings_root = ET.Element("resources")
    strings_tree = ET.ElementTree(strings_root)
if strings_root.find("string[@name='dayline_steps_widget_description']") is None:
    string = ET.SubElement(strings_root, "string", {"name": "dayline_steps_widget_description"})
    string.text = "Шаги за сегодня"
ET.indent(strings_tree, space="    ")
strings_tree.write(strings_path, encoding="utf-8", xml_declaration=True)
