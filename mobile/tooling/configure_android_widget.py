from pathlib import Path
import re
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ANDROID = "{http://schemas.android.com/apk/res/android}"
manifest_path = ROOT / "android/app/src/main/AndroidManifest.xml"
strings_path = ROOT / "android/app/src/main/res/values/strings.xml"
main_source_dir = ROOT / "android/app/src/main"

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

if not any(
    node.tag == "package"
    and node.attrib.get(ANDROID + "name") == "com.google.android.apps.healthdata"
    for node in queries
):
    ET.SubElement(queries, "package", {ANDROID + "name": "com.google.android.apps.healthdata"})

rationale_action = "androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"
if not any(
    action.attrib.get(ANDROID + "name") == rationale_action
    for intent in queries.findall("intent")
    for action in intent.findall("action")
):
    intent = ET.SubElement(queries, "intent")
    ET.SubElement(intent, "action", {ANDROID + "name": rationale_action})

application = manifest.find("application")
if application is None:
    raise SystemExit("AndroidManifest.xml has no <application> element")

main_activity = next(
    (
        node
        for node in application.findall("activity")
        if node.attrib.get(ANDROID + "name", "").endswith(".MainActivity")
        or node.attrib.get(ANDROID + "name") == "MainActivity"
    ),
    None,
)
if main_activity is None:
    raise SystemExit("AndroidManifest.xml has no MainActivity declaration")

if not any(
    action.attrib.get(ANDROID + "name") == rationale_action
    for intent_filter in main_activity.findall("intent-filter")
    for action in intent_filter.findall("action")
):
    rationale_filter = ET.SubElement(main_activity, "intent-filter")
    ET.SubElement(rationale_filter, "action", {ANDROID + "name": rationale_action})

receiver = next(
    (
        node
        for node in application.findall("receiver")
        if node.attrib.get(ANDROID + "name") == ".DaylineStepsWidgetProvider"
    ),
    None,
)
if receiver is None:
    receiver = ET.SubElement(
        application,
        "receiver",
        {
            ANDROID + "name": ".DaylineStepsWidgetProvider",
            ANDROID + "label": "Dayline — шаги",
            ANDROID + "exported": "true",
        },
    )

intent_filter = receiver.find("intent-filter")
if intent_filter is None:
    intent_filter = ET.SubElement(receiver, "intent-filter")
if not any(
    node.attrib.get(ANDROID + "name") == "android.appwidget.action.APPWIDGET_UPDATE"
    for node in intent_filter.findall("action")
):
    ET.SubElement(
        intent_filter,
        "action",
        {ANDROID + "name": "android.appwidget.action.APPWIDGET_UPDATE"},
    )

metadata = next(
    (
        node
        for node in receiver.findall("meta-data")
        if node.attrib.get(ANDROID + "name") == "android.appwidget.provider"
    ),
    None,
)
if metadata is None:
    ET.SubElement(
        receiver,
        "meta-data",
        {
            ANDROID + "name": "android.appwidget.provider",
            ANDROID + "resource": "@xml/dayline_steps_widget_info",
        },
    )

# Health Connect's permission flow requires a ComponentActivity on Android 14+.
main_activity_files = list(main_source_dir.rglob("MainActivity.kt")) + list(
    main_source_dir.rglob("MainActivity.java")
)
if not main_activity_files:
    raise SystemExit("Could not find generated MainActivity.kt or MainActivity.java")

for activity_path in main_activity_files:
    source = activity_path.read_text(encoding="utf-8")
    updated = re.sub(r"\bFlutterActivity\b", "FlutterFragmentActivity", source)
    if updated != source:
        activity_path.write_text(updated, encoding="utf-8")
    if "FlutterFragmentActivity" not in updated:
        raise SystemExit(f"Could not switch {activity_path.name} to FlutterFragmentActivity")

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

// The health plugin now requires Android API 26 or newer. Keep the generated
// Flutter scaffold aligned with that requirement instead of failing at manifest merge.
gradle_candidates = [
    ROOT / "android/app/build.gradle.kts",
    ROOT / "android/app/build.gradle",
]
gradle_path = next((path for path in gradle_candidates if path.exists()), None)
if gradle_path is None:
    raise SystemExit("Could not find generated android/app/build.gradle(.kts)")

gradle_source = gradle_path.read_text(encoding="utf-8")
gradle_updated, replacements = re.subn(
    r"(?m)^(\s*minSdk\s*=\s*)flutter\.minSdkVersion\s*$",
    r"\g<1>26",
    gradle_source,
)
if replacements == 0:
    gradle_updated, replacements = re.subn(
        r"(?m)^(\s*minSdkVersion\s+)flutter\.minSdkVersion\s*$",
        r"\g<1>26",
        gradle_source,
    )
if replacements == 0 and not re.search(r"(?m)^\s*minSdk\s*=\s*26\s*$|^\s*minSdkVersion\s+26\s*$", gradle_source):
    raise SystemExit("Could not set Android minSdk to 26 in the generated app Gradle file")
if replacements:
    gradle_path.write_text(gradle_updated, encoding="utf-8")
