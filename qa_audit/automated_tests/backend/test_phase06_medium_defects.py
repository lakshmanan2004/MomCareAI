"""Regression tests for Phase 06 (DEF-008..DEF-013)."""

from __future__ import annotations

from datetime import date, timedelta
from types import SimpleNamespace
from unittest.mock import patch

import pytest
from fastapi import HTTPException

from app.core.config import Settings
from app.services.family_service import FamilyService
from app.services.pregnancy_service import PregnancyService
from app.services.storage_service import StorageConfigurationError, StorageService


@pytest.mark.parametrize(
    "raw,expected",
    [
        ("true", True),
        ("TRUE", True),
        ("1", True),
        ("yes", True),
        ("on", True),
        ("false", False),
        ("FALSE", False),
        ("0", False),
        ("no", False),
        ("off", False),
        ("", False),
        ("WARN", False),
        ("INFO", False),
        ("release", False),
    ],
)
def test_def_008_debug_parsing_handles_valid_and_host_values(raw, expected):
    s = Settings(_env_file=None, DEBUG=raw)
    assert s.DEBUG is expected


def test_def_009_overdue_vs_needs_date_review_flags():
    lmp = date(2026, 1, 1)
    term = PregnancyService.calculate_pregnancy_progress(
        last_menstrual_period=lmp, today=lmp + timedelta(days=280)
    )
    assert term["is_overdue"] is False
    assert term["needs_date_review"] is False

    overdue = PregnancyService.calculate_pregnancy_progress(
        last_menstrual_period=lmp, today=lmp + timedelta(days=294)
    )
    assert overdue["is_overdue"] is True
    assert overdue["needs_date_review"] is False

    stale = PregnancyService.calculate_pregnancy_progress(
        last_menstrual_period=lmp, today=lmp + timedelta(days=320)
    )
    assert stale["is_overdue"] is True
    assert stale["needs_date_review"] is True


def test_def_012_supabase_https_required_in_production_only(monkeypatch):
    monkeypatch.setattr("app.services.storage_service.settings.SUPABASE_URL", "http://local.supabase.test")
    monkeypatch.setattr("app.services.storage_service.settings.SUPABASE_SERVICE_ROLE_KEY", "dummy")
    monkeypatch.setattr("app.services.storage_service.settings.SUPABASE_STORAGE_BUCKET", "health-records")

    monkeypatch.setattr("app.services.storage_service.settings.APP_ENV", "development")
    assert StorageService._get_config()[0].startswith("http://")

    monkeypatch.setattr("app.services.storage_service.settings.APP_ENV", "production")
    with pytest.raises(StorageConfigurationError, match="HTTPS"):
        StorageService._get_config()


def test_def_013_rolls_back_orphan_auth_user_if_accept_fails(monkeypatch):
    code, digest = FamilyService._generate_invite_code()
    deleted_uids = []

    monkeypatch.setattr(
        "app.services.family_service.FamilyRepository.get_pending_invitation_by_email",
        staticmethod(lambda email: {"invitation_id": "inv-race", "invite_code_hash": digest, "code_attempts": 0}),
    )
    monkeypatch.setattr("app.services.family_service.initialize_firebase", lambda: object())
    monkeypatch.setattr(
        "app.services.family_service.firebase_auth.create_user",
        lambda **kwargs: SimpleNamespace(uid="dad-orphan-1"),
    )
    monkeypatch.setattr(
        "app.services.family_service.firebase_auth.delete_user",
        lambda uid, app=None: deleted_uids.append(uid),
    )
    monkeypatch.setattr("app.services.family_service.UserRepository.create_user", staticmethod(lambda uid, data: None))
    monkeypatch.setattr(
        "app.services.family_service.FamilyRepository.accept_invitation",
        staticmethod(lambda **kwargs: None),
    )

    with pytest.raises(HTTPException) as exc:
        FamilyService.claim_invitation_with_code(
            email="dad@example.test",
            invite_code=code,
            password="StrongPassword123!",
        )
    assert exc.value.status_code == 409
    assert deleted_uids == ["dad-orphan-1"]
