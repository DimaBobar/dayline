from pathlib import Path
import plistlib

ROOT = Path(__file__).resolve().parents[1]
ios = ROOT / "ios"
info_path = ios / "Runner" / "Info.plist"
with info_path.open("rb") as f:
    info = plistlib.load(f)

info["CFBundleDisplayName"] = "Dayline"
info["NSMotionUsageDescription"] = "Dayline uses motion data to estimate your daily step count."
info["NSHealthShareUsageDescription"] = "Dayline can read step-count history when supported by the current signing profile."
info["NSHealthUpdateUsageDescription"] = "Dayline only writes health data when you explicitly enable a supported feature."
with info_path.open("wb") as f:
    plistlib.dump(info, f, sort_keys=False)

# A free Apple ID cannot reliably sign the App Group + HealthKit entitlements
# required by the WidgetKit variant. This personal sideload build intentionally
# omits those entitlements and the widget extension; the in-app pedometer
# fallback remains available where iOS grants motion access.
entitlements = ios / "Runner" / "Runner.entitlements"
if entitlements.exists():
    entitlements.unlink()

project = ios / "Runner.xcodeproj" / "project.pbxproj"
content = project.read_text(encoding="utf-8")
content = content.replace(
    "PRODUCT_BUNDLE_IDENTIFIER = com.example.dayline_mobile;",
    "PRODUCT_BUNDLE_IDENTIFIER = com.dayline.personal;"
)
content = content.replace(
    "PRODUCT_BUNDLE_IDENTIFIER = com.example.dayline_mobile",
    "PRODUCT_BUNDLE_IDENTIFIER = com.dayline.personal"
)
project.write_text(content, encoding="utf-8")
