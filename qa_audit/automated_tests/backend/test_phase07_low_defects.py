"""Regression tests for Phase 06 closure and Phase 07 (DEF-014..DEF-017)."""

from __future__ import annotations

from pathlib import Path
from types import SimpleNamespace

import pytest

from app.repositories.device_token_repository import DeviceTokenRepository
from app.services.family_service import FamilyService

ROOT = Path(__file__).resolve().parents[3]


def test_phase06_closure_flutter_ai_client_sends_utc_offset():
    src = (ROOT / "lib" / "core" / "network" / "ai_chat_api_client.dart").read_text(
        encoding="utf-8"
    )
    assert "'utc_offset': utcOffsetMinutes" in src
    assert "DateTime.now().timeZoneOffset.inMinutes.clamp(-720, 840)" in src


def test_phase06_closure_def_013_does_not_rollback_on_ambiguous_accept_error(monkeypatch):
    code, digest = FamilyService._generate_invite_code()
    deleted_uids = []

    monkeypatch.setattr(
        "app.services.family_service.FamilyRepository.get_pending_invitation_by_email",
        staticmethod(lambda email: {"invitation_id": "inv-amb", "invite_code_hash": digest, "code_attempts": 0}),
    )
    monkeypatch.setattr("app.services.family_service.initialize_firebase", lambda: object())
    monkeypatch.setattr(
        "app.services.family_service.firebase_auth.create_user",
        lambda **kwargs: SimpleNamespace(uid="dad-amb-1"),
    )
    monkeypatch.setattr(
        "app.services.family_service.firebase_auth.delete_user",
        lambda uid, app=None: deleted_uids.append(uid),
    )
    monkeypatch.setattr("app.services.family_service.UserRepository.create_user", staticmethod(lambda uid, data: None))

    def _boom(**kwargs):
        raise RuntimeError("network timeout after commit")

    monkeypatch.setattr("app.services.family_service.FamilyRepository.accept_invitation", staticmethod(_boom))

    with pytest.raises(RuntimeError, match="timeout"):
        FamilyService.claim_invitation_with_code(
            email="dad@example.test",
            invite_code=code,
            password="StrongPassword123!",
        )
    assert deleted_uids == []


def test_def_014_device_token_register_avoids_redundant_read(monkeypatch):
    get_calls = 0
    saved = {}

    class _FakeSnap:
        def to_dict(self):
            return {"uid": "u1", "created_at": "ts-original"}

    class _FakeRef:
        def get(self):
            nonlocal get_calls
            get_calls += 1
            return _FakeSnap()

        def set(self, data):
            saved.update(data)

    class _FakeDB:
        def collection(self, name):
            return self

        def document(self, doc_id):
            return _FakeRef()

    monkeypatch.setattr("app.repositories.device_token_repository.get_firestore_client", lambda: _FakeDB())
    DeviceTokenRepository.register("u1", "tok-abc", "android")
    assert get_calls == 1
    assert saved["created_at"] == "ts-original"


def test_def_014_def_016_def_017_fcm_service_static_checks():
    src = (
        ROOT / "lib" / "core" / "notifications" / "firebase_messaging_service.dart"
    ).read_text(encoding="utf-8")
    # DEF-014: bounded retry & no raw token logging
    assert "_registerWithRetry" in src
    assert "debugPrint(" in src
    assert "$token" not in src
    # DEF-016: runtime platform detection (no hardcoded platform = 'android')
    assert "const platform = 'android'" not in src
    assert "detectPlatform()" in src
    assert "TargetPlatform.android" in src
    assert "TargetPlatform.iOS" in src
    # DEF-017: top-level background handler registered with entry-point pragma
    assert "@pragma('vm:entry-point')" in src
    assert "FirebaseMessaging.onBackgroundMessage(momCareFirebaseBackgroundHandler)" in src


def test_def_017_care_photo_cleanup_is_non_fatal_and_render_documented():
    care_src = (ROOT / "backend" / "app" / "api" / "v1" / "endpoints" / "care.py").read_text(
        encoding="utf-8"
    )
    assert "Retired memory photo cleanup deferred" in care_src
    render_src = (ROOT / "render.yaml").read_text(encoding="utf-8")
    assert "cold starts" in render_src.lower()
    assert "plan: free" in render_src
