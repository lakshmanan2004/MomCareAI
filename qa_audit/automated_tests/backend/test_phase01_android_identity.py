"""Regression tests for Phase 01 (DEF-001, DEF-002): Android signing & package identity."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]


def test_def_001_release_build_does_not_use_debug_signing():
    gradle = (ROOT / "android" / "app" / "build.gradle.kts").read_text(encoding="utf-8")
    assert 'signingConfigs.getByName("debug")' not in gradle
    assert "key.properties" in gradle
    assert "isReleaseBuildRequested" in gradle
    assert "GradleException" in gradle


def test_def_001_key_properties_example_present_and_ignored():
    example = ROOT / "android" / "key.properties.example"
    assert example.exists()
    content = example.read_text(encoding="utf-8")
    assert "REPLACE_WITH_STORE_PASSWORD" in content
    assert "REPLACE_WITH_KEY_PASSWORD" in content
    gitignore = (ROOT / ".gitignore").read_text(encoding="utf-8")
    assert "key.properties" in gitignore
    assert "*.jks" in gitignore
    assert "*.keystore" in gitignore


def test_def_002_no_example_application_id_in_gradle_or_main_activity():
    gradle = (ROOT / "android" / "app" / "build.gradle.kts").read_text(encoding="utf-8")
    assert "com.example.momcareai" not in gradle
    assert 'namespace = "com.momcareai.app"' in gradle
    assert '?: "com.momcareai.app"' in gradle

    new_activity = (
        ROOT / "android" / "app" / "src" / "main" / "kotlin" / "com" / "momcareai" / "app" / "MainActivity.kt"
    )
    old_activity = (
        ROOT / "android" / "app" / "src" / "main" / "kotlin" / "com" / "example" / "momcareai" / "MainActivity.kt"
    )
    assert new_activity.exists()
    assert not old_activity.exists()
    assert new_activity.read_text(encoding="utf-8").startswith("package com.momcareai.app")
