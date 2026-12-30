"""Static regression tests for Phase 05 (DEF-006): Android exact-alarm permission compliance."""

import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
ANDROID_NS = "{http://schemas.android.com/apk/res/android}"
TOOLS_NS = "{http://schemas.android.com/tools}"


def test_def_006_main_manifest_removes_use_exact_alarm():
    manifest = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
    tree = ET.parse(manifest)
    root = tree.getroot()
    perms = root.findall("uses-permission")
    exact_entries = [
        p for p in perms if p.attrib.get(f"{ANDROID_NS}name") == "android.permission.USE_EXACT_ALARM"
    ]
    assert len(exact_entries) == 1
    assert exact_entries[0].attrib.get(f"{TOOLS_NS}node") == "remove"

    schedule_entries = [
        p for p in perms if p.attrib.get(f"{ANDROID_NS}name") == "android.permission.SCHEDULE_EXACT_ALARM"
    ]
    assert len(schedule_entries) == 1


def test_def_006_debug_and_profile_manifests_do_not_declare_use_exact_alarm():
    for variant in ("debug", "profile"):
        manifest = ROOT / "android" / "app" / "src" / variant / "AndroidManifest.xml"
        text = manifest.read_text(encoding="utf-8")
        assert "USE_EXACT_ALARM" not in text
        if variant == "profile":
            assert 'usesCleartextTraffic="true"' not in text


def test_def_006_notification_scheduler_checks_capability_and_falls_back():
    src = (ROOT / "lib" / "core" / "notifications" / "notification_scheduler.dart").read_text(
        encoding="utf-8"
    )
    assert "canScheduleExactNotifications()" in src
    assert "AndroidScheduleMode.inexactAllowWhileIdle" in src
    assert "requestExactAlarmsPermission" not in src
    assert "best-effort" in src.lower()
    assert "emergency" in src.lower()
