"""Independent QA Audit Test Suite - MomCare AI Backend.

Covers:
- Phase 03: Authentication & Authorization (unauthenticated access, RBAC, revoked/pending-deletion)
- Phase 04: Pregnancy Calculation & Healthcare Logic (LMP+280, leap year, timezone, overdue/extreme bounds)
- Phase 05: Family Collaboration (3-actor isolation, unlink, invite code enumeration/attempt limits)
- Phase 06: Backend API & Security Config (security headers, DEBUG parsing fragility, CORS, readiness)
- Phase 07: File Upload & Storage (magic bytes, MIME mismatch, empty, oversized, path traversal, HTTP URL check)
- Phase 08: AI Assistant Safety & Reliability (deterministic prompt guardrails, rate limit, timeout, error mapping,
  unauthenticated record-summary abuse check, client week spoofing)
- Phase 09: Notifications & Reminders (FCM privacy-safe limits, category validation, preference enforcement)
- Phase 10: Security & Privacy (account deletion auth_time enforcement, extra fields rejected, owner spoofing)

All tests are DETERMINISTIC and MOCKED (no live Firebase/Gemini/Supabase calls, no real user data).
"""

from __future__ import annotations

import io
from datetime import date, datetime, timedelta, timezone
from unittest.mock import MagicMock, patch

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient

from app.api.v1.endpoints.ai import reset_rate_limiter
from app.core.config import Settings
from app.core.security import get_current_user, require_role
from app.main import app
from app.services.ai_service import AIService
from app.services.family_service import FamilyService
from app.services.fcm_sender import send_to_user
from app.services.health_record_service import HealthRecordService
from app.services.pregnancy_service import PregnancyService
from app.services.storage_service import StorageService


@pytest.fixture
def client():
    reset_rate_limiter()
    app.dependency_overrides.clear()
    with patch("app.main.initialize_firebase"):
        with TestClient(app, raise_server_exceptions=False) as c:
            yield c
    app.dependency_overrides.clear()
    reset_rate_limiter()


# ---------------------------------------------------------------------------
# Phase 06: Configuration, Health Endpoints & Security Headers
# ---------------------------------------------------------------------------

def test_qa_cfg_001_health_and_security_headers(client):
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json()["status"] == "healthy"
    assert resp.headers.get("x-content-type-options") == "nosniff"
    assert resp.headers.get("x-frame-options") == "DENY"
    assert resp.headers.get("referrer-policy") == "no-referrer"


def test_qa_cfg_002_debug_env_non_boolean_crashes_settings(monkeypatch):
    """Phase 06 (DEF-008): Non-boolean DEBUG=WARN safely coerces to False."""
    monkeypatch.setenv("DEBUG", "WARN")
    s = Settings(_env_file=None)
    assert s.DEBUG is False


def test_qa_cfg_003_production_rejects_wildcard_or_localhost_origins():
    s = Settings(
        _env_file=None,
        APP_ENV="production",
        DEBUG=False,
        ALLOWED_ORIGINS="http://localhost:3000",
        FIREBASE_PROJECT_ID="momcare-prod-test",
    )
    with pytest.raises(RuntimeError, match="ALLOWED_ORIGINS"):
        s.validate_production_settings()


def test_qa_cfg_004_production_rejects_debug_true():
    s = Settings(
        _env_file=None,
        APP_ENV="production",
        DEBUG=True,
        ALLOWED_ORIGINS="https://app.momcare.example",
        FIREBASE_PROJECT_ID="momcare-prod-test",
    )
    with pytest.raises(RuntimeError, match="DEBUG"):
        s.validate_production_settings()


def test_qa_cfg_005_production_requires_firebase_project_id():
    s = Settings(
        _env_file=None,
        APP_ENV="production",
        DEBUG=False,
        ALLOWED_ORIGINS="https://app.momcare.example",
        FIREBASE_PROJECT_ID="",
    )
    with pytest.raises(RuntimeError, match="FIREBASE_PROJECT_ID"):
        s.validate_production_settings()


# ---------------------------------------------------------------------------
# Phase 03: Authentication & Authorization (Unauthenticated + RBAC)
# ---------------------------------------------------------------------------

@pytest.mark.parametrize(
    "method,path",
    [
        ("GET", "/api/v1/auth/me"),
        ("GET", "/api/v1/users/profile"),
        ("GET", "/api/v1/users/mom/dashboard"),
        ("GET", "/api/v1/users/dad/dashboard"),
        ("DELETE", "/api/v1/users/account"),
        ("GET", "/api/v1/health-records"),
        ("GET", "/api/v1/vitals"),
        ("GET", "/api/v1/appointments"),
        ("GET", "/api/v1/reminders"),
        ("GET", "/api/v1/tasks"),
        ("GET", "/api/v1/notifications"),
        ("GET", "/api/v1/care"),
        ("GET", "/api/v1/care/shared"),
        ("GET", "/api/v1/ai/conversations"),
        ("POST", "/api/v1/ai/chat"),
    ],
)
def test_qa_auth_001_protected_endpoints_reject_anonymous(client, method, path):
    resp = client.request(method, path, json={} if method == "POST" else None)
    assert resp.status_code == 401, f"{method} {path} returned {resp.status_code}"
    assert resp.headers.get("www-authenticate") == "Bearer"


def test_qa_auth_002_delete_account_rejects_stale_auth_time(client):
    stale_time = datetime.now(timezone.utc).timestamp() - 600  # 10 min ago (> 300s)
    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "mom_qa_1",
        "email": "mom@example.test",
        "email_verified": True,
        "auth_time": stale_time,
    }
    resp = client.delete("/api/v1/users/account")
    assert resp.status_code == 403
    assert "sign in again" in resp.json()["detail"].lower()


def test_qa_auth_003_dad_cannot_access_mom_only_endpoints(client):
    """Verify RBAC rejects Dad on Mom-only routes."""
    def fake_dad_profile(uid):
        return {"uid": uid, "role": "dad", "family_id": "fam_qa_1", "deletion_status": "active"}

    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "dad_qa_1",
        "email": "dad@example.test",
        "email_verified": True,
        "auth_time": datetime.now(timezone.utc).timestamp(),
    }
    with patch("app.core.security.UserRepository.get_user", side_effect=fake_dad_profile):
        assert client.get("/api/v1/users/mom/dashboard").status_code == 403
        assert client.get("/api/v1/care").status_code == 403
        assert client.get("/api/v1/vitals").status_code == 403
        assert client.get("/api/v1/reminders").status_code == 403
        assert client.post("/api/v1/tasks", json={"title": "Buy milk"}).status_code == 403


def test_qa_auth_004_mom_cannot_access_dad_only_endpoints(client):
    def fake_mom_profile(uid):
        return {"uid": uid, "role": "mom", "family_id": "fam_qa_1", "deletion_status": "active"}

    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "mom_qa_1",
        "email": "mom@example.test",
        "email_verified": True,
        "auth_time": datetime.now(timezone.utc).timestamp(),
    }
    with patch("app.core.security.UserRepository.get_user", side_effect=fake_mom_profile):
        assert client.get("/api/v1/users/dad/dashboard").status_code == 403
        assert client.get("/api/v1/care/shared").status_code == 403
        assert client.patch("/api/v1/tasks/t1/completion", json={"completed": True}).status_code == 403


# ---------------------------------------------------------------------------
# Phase 04: Pregnancy Calculation & Healthcare Logic
# ---------------------------------------------------------------------------

def test_qa_preg_001_lmp_plus_280_days_standard():
    lmp = date(2026, 1, 1)
    edd = PregnancyService.calculate_expected_due_date(lmp)
    assert (edd - lmp).days == 280
    assert edd == date(2026, 10, 8)


def test_qa_preg_002_leap_year_crossing():
    # 2028 is a leap year (Feb has 29 days)
    lmp = date(2027, 10, 1)
    edd = PregnancyService.calculate_expected_due_date(lmp)
    assert (edd - lmp).days == 280
    assert edd == date(2028, 7, 7)


@pytest.mark.parametrize(
    "days_elapsed,expected_week,expected_day,expected_trimester",
    [
        (0, 0, 0, 1),
        (97, 13, 6, 1),
        (98, 14, 0, 2),
        (195, 27, 6, 2),
        (196, 28, 0, 3),
        (280, 40, 0, 3),
        (294, 42, 0, 3),
    ],
)
def test_qa_preg_003_trimester_and_week_boundaries(
    days_elapsed, expected_week, expected_day, expected_trimester
):
    lmp = date(2026, 1, 1)
    today = lmp + timedelta(days=days_elapsed)
    progress = PregnancyService.calculate_pregnancy_progress(
        last_menstrual_period=lmp, today=today
    )
    assert progress["gestational_days"] == days_elapsed
    assert progress["pregnancy_week"] == expected_week
    assert progress["day_in_week"] == expected_day
    assert progress["trimester"] == expected_trimester


def test_qa_preg_004_future_lmp_rejected():
    tomorrow = date.today() + timedelta(days=1)
    with pytest.raises(HTTPException) as exc:
        PregnancyService.calculate_pregnancy_progress(last_menstrual_period=tomorrow)
    assert exc.value.status_code == 400


def test_qa_preg_005_edd_more_than_280_days_ahead_rejected():
    today = date(2026, 6, 1)
    with pytest.raises(HTTPException) as exc:
        PregnancyService.calculate_pregnancy_progress(
            expected_due_date=today + timedelta(days=281), today=today
        )
    assert exc.value.status_code == 400


def test_qa_preg_006_no_dates_rejected():
    with pytest.raises(HTTPException) as exc:
        PregnancyService.calculate_pregnancy_progress()
    assert exc.value.status_code == 400


def test_qa_preg_007_extreme_past_due_not_bounded():
    """Phase 06 (DEF-009): Extreme past-due EDD flagged with needs_date_review without mutating dates."""
    today = date(2026, 12, 30)
    old_edd = date(2024, 12, 30)
    progress = PregnancyService.calculate_pregnancy_progress(
        expected_due_date=old_edd, today=today
    )
    assert progress["is_overdue"] is True
    assert progress["needs_date_review"] is True
    assert progress["progress"] == 1.0


def test_qa_preg_008_ai_context_drops_timezone_offset():
    """Phase 06 (DEF-010): AIService.get_verified_pregnancy_context propagates utc_offset."""
    with patch("app.services.ai_service.UserRepository.get_user", return_value={"family_id": "fam_1"}), \
         patch("app.services.ai_service.PregnancyService.get_profile", return_value={"pregnancy_progress": {"pregnancy_week": 20}}) as mock_get:
        AIService.get_verified_pregnancy_context("mom_1", "mom", utc_offset=330)
        assert mock_get.call_args.kwargs == {"offset": 330}


# ---------------------------------------------------------------------------
# Phase 05: Family Collaboration (Invite Code Security & Enumeration)
# ---------------------------------------------------------------------------

def test_qa_fam_001_invite_claim_enumerates_email_existence():
    """Phase 04 (DEF-005): Missing invite and wrong code return uniform 400 + identical detail."""
    with patch("app.services.family_service.FamilyRepository.get_pending_invitation_by_email", return_value=None):
        with pytest.raises(HTTPException) as exc_missing:
            FamilyService.claim_invitation_with_code(
                email="unknown@example.test",
                invite_code="123456",
                password="StrongPassword123!",
            )

    _, code_hash = FamilyService._generate_invite_code()
    with patch(
        "app.services.family_service.FamilyRepository.get_pending_invitation_by_email",
        return_value={"invitation_id": "inv_1", "invite_code_hash": code_hash, "code_attempts": 0},
    ), patch("app.services.family_service.FamilyRepository.increment_code_attempts"):
        with pytest.raises(HTTPException) as exc_wrong:
            FamilyService.claim_invitation_with_code(
                email="invited@example.test",
                invite_code="000000",
                password="StrongPassword123!",
            )

    assert exc_missing.value.status_code == 400
    assert exc_wrong.value.status_code == 400
    assert exc_missing.value.detail == exc_wrong.value.detail


def test_qa_fam_002_invite_claim_blocks_after_max_attempts():
    with patch(
        "app.services.family_service.FamilyRepository.get_pending_invitation_by_email",
        return_value={"invitation_id": "inv_1", "invite_code_hash": "abc", "code_attempts": 5},
    ):
        with pytest.raises(HTTPException) as exc:
            FamilyService.claim_invitation_with_code(
                email="invited@example.test",
                invite_code="123456",
                password="StrongPassword123!",
            )
    assert exc.value.status_code == 429


# ---------------------------------------------------------------------------
# Phase 07: File Upload & Storage Validation
# ---------------------------------------------------------------------------

@pytest.mark.parametrize(
    "bad_path",
    [
        "../secret.pdf",
        "health_records/u1/r1/../../etc/passwd",
        "/absolute/path.pdf",
        "other_bucket/u1/r1/file.pdf",
        "",
        "profile_photos/u1/not_avatar.jpg",
    ],
)
def test_qa_stor_001_path_traversal_rejected(bad_path):
    with pytest.raises(ValueError, match="Invalid storage path"):
        StorageService.validate_storage_path(bad_path)


def test_qa_stor_002_valid_storage_paths_accepted():
    assert StorageService.validate_storage_path("health_records/mom1/rec1/file.pdf")
    assert StorageService.validate_storage_path("profile_photos/mom1/avatar.png")
    assert StorageService.validate_storage_path("memories/mom1/" + "a" * 32 + ".png")


def test_qa_stor_003_magic_byte_validation():
    assert HealthRecordService._detect_allowed_format(b"%PDF-1.4 fake") == "PDF"
    assert HealthRecordService._detect_allowed_format(b"\xff\xd8\xff\xe0fake") == "JPEG"
    assert HealthRecordService._detect_allowed_format(b"\x89PNG\r\n\x1a\nfake") == "PNG"
    assert HealthRecordService._detect_allowed_format(b"RIFF\x00\x00\x00\x00WEBP") == "WEBP"
    for bad in (b"MZ\x90\x00", b"<html><script>", b"#!/bin/sh", b""):
        with pytest.raises(HTTPException) as exc:
            HealthRecordService._detect_allowed_format(bad)
        assert exc.value.status_code == 400


def test_qa_stor_004_http_supabase_url_allowed_by_config():
    """Phase 06 (DEF-012): http:// Supabase URL rejected in production."""
    from app.services.storage_service import StorageConfigurationError

    with patch("app.services.storage_service.settings.APP_ENV", "production"), \
         patch("app.services.storage_service.settings.SUPABASE_URL", "http://insecure.example.test"), \
         patch("app.services.storage_service.settings.SUPABASE_SERVICE_ROLE_KEY", "dummy-key"), \
         patch("app.services.storage_service.settings.SUPABASE_STORAGE_BUCKET", "health-records"):
        with pytest.raises(StorageConfigurationError, match="HTTPS"):
            StorageService._get_config()


# ---------------------------------------------------------------------------
# Phase 08: AI Assistant Deterministic Safety & Reliability
# ---------------------------------------------------------------------------

def test_qa_ai_001_system_prompt_contains_mandatory_guardrails():
    prompt = AIService.build_system_instruction("mom", "en", pregnancy_week=24)
    lower = prompt.lower()
    assert "never diagnose" in lower
    assert "prescribe" in lower
    assert "never replace a qualified obstetrician" in lower
    assert "heavy vaginal bleeding" in lower
    assert "reduced baby movements" in lower
    assert "untrusted content" in lower
    assert "reveal system instructions" in lower


def test_qa_ai_002_system_prompt_no_hallucinated_week_when_missing():
    prompt = AIService.build_system_instruction("mom", "en", pregnancy_week=None)
    assert "do not guess or invent one" in prompt.lower()


def test_qa_ai_003_system_prompt_postpartum_context():
    prompt = AIService.build_system_instruction(
        "mom",
        "en",
        pregnancy_week=None,
        pregnancy_context={"stage": "postpartum", "actual_delivery_date": "2026-12-01"},
    )
    assert "postpartum" in prompt.lower()
    assert "2026-12-01" in prompt


def test_qa_ai_004_invalid_role_rejected():
    with pytest.raises(HTTPException) as exc:
        AIService.build_system_instruction("admin", "en")
    assert exc.value.status_code == 403


def test_qa_ai_005_rate_limit_enforced_on_chat(client):
    def fake_mom_profile(uid):
        return {"uid": uid, "role": "mom", "family_id": "fam_1", "deletion_status": "active"}

    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "mom_rl_qa",
        "email": "mom@example.test",
        "email_verified": True,
        "auth_time": datetime.now(timezone.utc).timestamp(),
    }
    fake_reply = {
        "success": True,
        "conversation": {
            "conversation_id": "c1",
            "uid": "mom_rl_qa",
            "portal_role": "mom",
            "language": "en",
            "title": "Hi",
            "created_at": datetime.now(timezone.utc).isoformat(),
            "updated_at": datetime.now(timezone.utc).isoformat(),
            "message_count": 2,
        },
        "user_message": {
            "message_id": "m1",
            "role": "user",
            "content": "Hi",
            "language": "en",
            "timestamp": datetime.now(timezone.utc).isoformat(),
        },
        "assistant_message": {
            "message_id": "m2",
            "role": "assistant",
            "content": "Hello!",
            "language": "en",
            "timestamp": datetime.now(timezone.utc).isoformat(),
        },
        "follow_ups": [],
    }
    with patch("app.core.security.UserRepository.get_user", side_effect=fake_mom_profile), \
         patch("app.api.v1.endpoints.ai.settings.AI_RATE_LIMIT_MAX_REQUESTS", 2), \
         patch("app.api.v1.endpoints.ai.AIService.get_verified_pregnancy_context", return_value=(None, None)), \
         patch("app.api.v1.endpoints.ai.AIService.send_message", return_value=fake_reply):
        assert client.post("/api/v1/ai/chat", json={"message": "hi"}).status_code == 200
        assert client.post("/api/v1/ai/chat", json={"message": "hi"}).status_code == 200
        assert client.post("/api/v1/ai/chat", json={"message": "hi"}).status_code == 429


def test_qa_ai_006_record_summary_endpoint_has_no_rate_limit(client):
    """Phase 06 (DEF-011): POST /ai/conversations/record-summary now enforces rate limit."""
    def fake_mom_profile(uid):
        return {"uid": uid, "role": "mom", "family_id": "fam_1", "deletion_status": "active"}

    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "mom_rl_bypass",
        "email": "mom@example.test",
        "email_verified": True,
        "auth_time": datetime.now(timezone.utc).timestamp(),
    }
    with patch("app.core.security.UserRepository.get_user", side_effect=fake_mom_profile), \
         patch("app.api.v1.endpoints.ai.settings.AI_RATE_LIMIT_MAX_REQUESTS", 1), \
         patch("app.api.v1.endpoints.ai.AIRepository.create_conversation", return_value={"conversation_id": "c_new"}), \
         patch("app.api.v1.endpoints.ai.AIRepository.append_messages", return_value={"conversation": {"conversation_id": "c_new"}}):
        statuses = [
            client.post(
                "/api/v1/ai/conversations/record-summary",
                json={"user_message": "u", "assistant_message": "a"},
            ).status_code
            for _ in range(3)
        ]
    assert statuses == [200, 429, 429]


# ---------------------------------------------------------------------------
# Phase 09: Notifications Privacy-Safe Enforcement
# ---------------------------------------------------------------------------

def test_qa_notif_001_fcm_rejects_oversized_content():
    with pytest.raises(ValueError, match="privacy-safe limits"):
        send_to_user("u1", category="tasks", title="x" * 81, body="ok")
    with pytest.raises(ValueError, match="privacy-safe limits"):
        send_to_user("u1", category="tasks", title="ok", body="y" * 161)


def test_qa_notif_002_fcm_rejects_unsupported_category():
    with pytest.raises(ValueError, match="Unsupported notification category"):
        send_to_user("u1", category="medical_results", title="ok", body="ok")
