from pathlib import Path
import re
import json
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ANDROID = "{http://schemas.android.com/apk/res/android}"
ET.register_namespace("android", "http://schemas.android.com/apk/res/android")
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

# Make the generated app explicitly use Flutter's v2 Android embedding. Some
# generated/scaffold variants omit this marker, which makes flutter build fail
# even when Gradle's assembleDebug task itself succeeds.
if application.attrib.get(ANDROID + "name") == "io.flutter.app.FlutterApplication":
    application.attrib[ANDROID + "name"] = "${applicationName}"

embedding_metadata = next(
    (
        node for node in application.findall("meta-data")
        if node.attrib.get(ANDROID + "name") == "flutterEmbedding"
    ),
    None,
)
if embedding_metadata is None:
    embedding_metadata = ET.SubElement(application, "meta-data")
embedding_metadata.attrib[ANDROID + "name"] = "flutterEmbedding"
embedding_metadata.attrib[ANDROID + "value"] = "2"

for node in list(application.findall("meta-data")):
    if node.attrib.get(ANDROID + "name") == "io.flutter.app.android.SplashScreenUntilFirstFrame":
        application.remove(node)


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

# Flutter's embedding detector reads the literal android:name prefix. Keep the
# standard Android namespace prefix when ElementTree serializes the manifest.
manifest_text = manifest_path.read_text(encoding="utf-8")
if 'android:name="flutterEmbedding"' not in manifest_text or 'android:value="2"' not in manifest_text:
    raise SystemExit("AndroidManifest.xml does not expose Flutter embedding v2 using the android namespace")
if 'android:name="io.flutter.app.FlutterApplication"' in manifest_text:
    raise SystemExit("Legacy FlutterApplication embedding reference remains in AndroidManifest.xml")
print("Verified AndroidManifest.xml declares Flutter embedding v2 with the android namespace")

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

# The health plugin now requires Android API 26 or newer. Keep the generated
# Flutter scaffold aligned with that requirement instead of failing at manifest merge.
gradle_candidates = [
    ROOT / "android/app/build.gradle.kts",
    ROOT / "android/app/build.gradle",
]
gradle_path = next((path for path in gradle_candidates if path.exists()), None)
if gradle_path is None:
    raise SystemExit("Could not find generated android/app/build.gradle(.kts)")

gradle_source = gradle_path.read_text(encoding="utf-8")

# Current AndroidX lifecycle artifacts require compileSdk 36+. Keep targetSdk
# unchanged; compileSdk only controls which API definitions are available.
gradle_source, compile_replacements = re.subn(
    r"(?m)^(\s*compileSdk\s*=\s*)(?:flutter\.compileSdkVersion|\d+)\s*$",
    r"\g<1>36",
    gradle_source,
)
if compile_replacements == 0:
    gradle_source, compile_replacements = re.subn(
        r"(?m)^(\s*compileSdkVersion\s+)(?:flutter\.compileSdkVersion|\d+)\s*$",
        r"\g<1>36",
        gradle_source,
    )
if compile_replacements == 0 and not re.search(
    r"(?m)^\s*compileSdk\s*=\s*36\s*$|^\s*compileSdkVersion\s+36\s*$",
    gradle_source,
):
    raise SystemExit("Could not set Android compileSdk to 36 in the generated app Gradle file")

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
# Always persist the normalized Gradle file and print the effective values
# so CI logs prove the API level used by the native Android build.
gradle_path.write_text(gradle_updated, encoding="utf-8")
print(f"Configured Android Gradle file: {gradle_path}")
print("\n".join(line.strip() for line in gradle_updated.splitlines()
                 if re.match(r"\s*(compileSdk|compileSdkVersion|minSdk|minSdkVersion)\b", line)))

# Flutter plugins can retain the Flutter SDK's older compileSdk even when the
# app module is raised to API 36. Read package roots from Flutter's resolved
# package_config so this works even when PUB_CACHE is customized.
package_config = ROOT / ".dart_tool/package_config.json"
package_roots = []
if package_config.exists():
    package_data = json.loads(package_config.read_text(encoding="utf-8"))
    for package in package_data.get("packages", []):
        root_uri = package.get("rootUri", "")
        if root_uri.startswith("file://"):
            from urllib.parse import unquote, urlparse
            package_root = Path(unquote(urlparse(root_uri).path))
        else:
            package_root = (package_config.parent / root_uri).resolve()
        if package_root.exists():
            package_roots.append(package_root)

# Also scan the standard pub cache. This makes the SDK alignment robust when
# Flutter's package_config uses a non-standard URI or the generated project
# has not yet written package_config at the first invocation.
pub_cache = Path.home() / ".pub-cache/hosted/pub.dev"
if pub_cache.is_dir():
    package_roots.extend(path for path in pub_cache.iterdir() if path.is_dir())
package_roots = list(dict.fromkeys(package_roots))
plugin_gradle_files = []
for package_root in package_roots:
    android_dir = package_root / "android"
    if android_dir.is_dir():
        plugin_gradle_files.extend(
            path for path in android_dir.glob("build.gradle*") if path.is_file()
        )
patched_plugins = []
for plugin_gradle_path in plugin_gradle_files:
    plugin_source = plugin_gradle_path.read_text(encoding="utf-8")
    lines = plugin_source.splitlines()
    is_kotlin_dsl = plugin_gradle_path.name.endswith(".kts")
    sdk_line = "compileSdk = 36" if is_kotlin_dsl else "compileSdkVersion 36"
    sdk_line_found = False
    for index, line in enumerate(lines):
        if re.match(r"^\s*compileSdk(?:Version)?\b", line) and not line.lstrip().startswith("//"):
            indent = line[:len(line) - len(line.lstrip())]
            lines[index] = indent + sdk_line
            sdk_line_found = True
    if not sdk_line_found:
        for index, line in enumerate(lines):
            if re.match(r"^\s*android\s*\{\s*$", line):
                indent = line[:len(line) - len(line.lstrip())] + "    "
                lines.insert(index + 1, indent + sdk_line)
                sdk_line_found = True
                break
    plugin_updated = "\n".join(lines) + ("\n" if plugin_source.endswith("\n") else "")
    if sdk_line_found and plugin_updated != plugin_source:
        plugin_gradle_path.write_text(plugin_updated, encoding="utf-8")
        patched_plugins.append(str(plugin_gradle_path))
print(f"Found {len(package_roots)} resolved Dart package roots")
print(f"Found {len(plugin_gradle_files)} package Android Gradle module file(s)")
print(f"Aligned {len(patched_plugins)} Android plugin module(s) to compileSdk 36")
for plugin_path in patched_plugins:
    print(f"  {plugin_path}")

# Generate a small native widget provider and its resources after Flutter scaffolding.
# The provider reads the values published by home_widget from shared preferences.
package_line = re.search(r"(?m)^\s*package\s+([A-Za-z0-9_.]+)", main_activity_files[0].read_text(encoding="utf-8"))
if package_line is None:
    raise SystemExit("Could not determine the generated Android package name")
package_name = package_line.group(1)
provider_path = main_activity_files[0].parent / "DaylineStepsWidgetProvider.kt"
provider_source = f'''package {package_name}

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class DaylineStepsWidgetProvider : AppWidgetProvider() {{
    override fun onUpdate(context: Context, manager: AppWidgetManager, widgetIds: IntArray) {{
        val preferences = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val savedDate = preferences.getString("dayline_steps_date", null)
        val steps = if (savedDate == today) preferences.getInt("dayline_steps_today", 0) else 0
        val goal = preferences.getInt("dayline_steps_goal", 10000).coerceAtLeast(1)
        widgetIds.forEach {{ id ->
            val views = RemoteViews(context.packageName, R.layout.dayline_steps_widget)
            views.setTextViewText(R.id.dayline_steps_count, String.format(Locale.getDefault(), "%,d", steps))
            views.setTextViewText(R.id.dayline_steps_goal, "${{(steps * 100 / goal).coerceAtMost(100)}}% цели · " + String.format(Locale.getDefault(), "%,d", goal))
            views.setProgressBar(R.id.dayline_steps_progress, goal, steps.coerceAtMost(goal), false)
            manager.updateAppWidget(id, views)
        }}
    }}
}}
'''
provider_path.write_text(provider_source, encoding="utf-8")

layout_dir = ROOT / "android/app/src/main/res/layout"
layout_dir.mkdir(parents=True, exist_ok=True)
(layout_dir / "dayline_steps_widget.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="#171923"
    android:orientation="vertical"
    android:padding="16dp">
    <TextView
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:text="DAYLINE · ШАГИ"
        android:textColor="#AAB4D0"
        android:textSize="12sp"
        android:textStyle="bold" />
    <TextView
        android:id="@+id/dayline_steps_count"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="8dp"
        android:text="0"
        android:textColor="#FFFFFF"
        android:textSize="30sp"
        android:textStyle="bold" />
    <ProgressBar
        android:id="@+id/dayline_steps_progress"
        style="?android:attr/progressBarStyleHorizontal"
        android:layout_width="match_parent"
        android:layout_height="8dp"
        android:layout_marginTop="8dp"
        android:max="10000"
        android:progress="0"
        android:progressTint="#7C8CFF" />
    <TextView
        android:id="@+id/dayline_steps_goal"
        android:layout_width="wrap_content"
        android:layout_height="wrap_content"
        android:layout_marginTop="6dp"
        android:text="0% цели · 10 000"
        android:textColor="#AAB4D0"
        android:textSize="11sp" />
</LinearLayout>
""", encoding="utf-8")

widget_info_dir = ROOT / "android/app/src/main/res/xml"
widget_info_dir.mkdir(parents=True, exist_ok=True)
(widget_info_dir / "dayline_steps_widget_info.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="180dp"
    android:minHeight="110dp"
    android:updatePeriodMillis="1800000"
    android:initialLayout="@layout/dayline_steps_widget"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen" />
""", encoding="utf-8")
