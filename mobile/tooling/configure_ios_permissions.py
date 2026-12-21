from pathlib import Path
import plistlib
import re

ROOT = Path(__file__).resolve().parents[1]
ios = ROOT / "ios"
info_path = ios / "Runner/Info.plist"
if info_path.exists():
    with info_path.open("rb") as f:
        info = plistlib.load(f)
    info["NSMotionUsageDescription"] = "Dayline uses motion data to display your daily step count."
    info["NSHealthShareUsageDescription"] = "Dayline reads step-count history to show your daily progress and seven-day history."
    info["NSHealthUpdateUsageDescription"] = "Dayline may update health data only when you explicitly enable a supported write feature."
    with info_path.open("wb") as f:
        plistlib.dump(info, f, sort_keys=False)

entitlements = ios / "Runner/Runner.entitlements"
entitlements.write_bytes(plistlib.dumps({
    "com.apple.developer.healthkit": True,
    "com.apple.security.application-groups": ["group.com.dayline.mobile"],
}, sort_keys=False))

project = ios / "Runner.xcodeproj/project.pbxproj"
if project.exists():
    content = project.read_text(encoding="utf-8")
    marker = "PRODUCT_BUNDLE_IDENTIFIER = com.example.dayline_mobile;"
    addition = marker + chr(10) + chr(9) * 4 + "CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;"
    content = content.replace(marker, addition)
    project.write_text(content, encoding="utf-8")
