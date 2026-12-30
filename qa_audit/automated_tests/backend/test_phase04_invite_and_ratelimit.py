"""Regression tests for Phase 04 (DEF-005, DEF-007).

All tests use isolated in-memory/mocked backends simulating shared multi-worker
storage and Firestore transactions. Live Firestore transaction tests require
an approved emulator or isolated Firebase project.
"""

from __future__ import annotations

import hashlib
import math
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from unittest.mock import patch

import pytest
from fastapi import FastAPI, HTTPException
from fastapi.testclient import TestClient

from app.api.v1.endpoints import families
from app.core.config import Settings, settings
from app.core.rate_limiter import (
    RateLimiter,
    RateLimitStore,
    resolve_client_ip,
    set_rate_limit_backend_for_tests,
)
from app.repositories.family_repository import FamilyRepository
from app.services.family_service import FamilyService


class _FakeSharedStore(RateLimitStore):
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.counts: dict[str, int] = {}

    def clear(self) -> None:
        with self.lock:
            self.counts.clear()

    def hit(self, doc_id: str, window_seconds: int, max_requests: int) -> tuple[bool, int]:
        window_id = int(time.time() // window_seconds)
        retry_after = max(1, math.ceil(((window_id + 1) * window_seconds) - time.time()))
        key = f"{doc_id}_{window_id}"
        with self.lock:
            count = self.counts.get(key, 0)
            if count >= max_requests:
                return False, retry_after
            self.counts[key] = count + 1
            return True, retry_after


class _FailingStore(RateLimitStore):
    def hit(self, doc_id: str, window_seconds: int, max_requests: int) -> tuple[bool, int]:
        raise RuntimeError("Firestore unavailable")


@pytest.fixture(autouse=True)
def _shared_store():
    store = _FakeSharedStore()
    set_rate_limit_backend_for_tests(store)
    yield store
    set_rate_limit_backend_for_tests(None)


def test_def_005_hmac_generation_and_legacy_sha256_compatibility(monkeypatch):
    monkeypatch.setattr(settings, "INVITE_CODE_SECRET", "a" * 40)
    code, digest = FamilyService._generate_invite_code()
    assert len(code) == 6 and code.isdigit()
    assert digest.startswith("hmac-v1:")
    assert FamilyService._verify_invite_code(code, digest) is True
    assert FamilyService._verify_invite_code("000000", digest) is False

    # Legacy unprefixed SHA-256 hash remains temporarily valid for in-flight invites.
    legacy_hash = hashlib.sha256(code.encode("utf-8")).hexdigest()
    assert FamilyService._verify_invite_code(code, legacy_hash) is True
    assert FamilyService._verify_invite_code("000000", legacy_hash) is False


def test_def_005_production_requires_invite_code_secret(monkeypatch):
    s = Settings(
        _env_file=None,
        APP_ENV="production",
        DEBUG=False,
        ALLOWED_ORIGINS="https://app.momcareai.example",
        FIREBASE_PROJECT_ID="momcare-prod-test",
        INVITE_CODE_SECRET="too-short",
    )
    with pytest.raises(RuntimeError, match="INVITE_CODE_SECRET"):
        s.validate_production_settings()

    monkeypatch.setattr(settings, "APP_ENV", "production")
    monkeypatch.setattr(settings, "INVITE_CODE_SECRET", "")
    with pytest.raises(HTTPException) as exc:
        FamilyService._invite_hmac_secret()
    assert exc.value.status_code == 503


def test_def_005_uniform_error_for_missing_and_wrong_code():
    with patch.object(FamilyRepository, "get_pending_invitation_by_email", return_value=None):
        with pytest.raises(HTTPException) as missing:
            FamilyService.claim_invitation_with_code(
                email="nobody@example.test", invite_code="123456", password="StrongPassword123!"
            )

    _, digest = FamilyService._generate_invite_code()
    with patch.object(
        FamilyRepository,
        "get_pending_invitation_by_email",
        return_value={"invitation_id": "inv_1", "invite_code_hash": digest, "code_attempts": 0},
    ), patch.object(FamilyRepository, "increment_code_attempts"):
        with pytest.raises(HTTPException) as wrong:
            FamilyService.claim_invitation_with_code(
                email="invited@example.test", invite_code="000000", password="StrongPassword123!"
            )

    assert missing.value.status_code == 400
    assert wrong.value.status_code == 400
    assert missing.value.detail == wrong.value.detail


def test_def_005_transactional_attempt_counter_locks_at_max(monkeypatch):
    """Simulates atomic Firestore transaction across concurrent wrong-code attempts."""
    state = {
        "status": "pending",
        "code_attempts": 0,
        "expires_at": datetime.now(timezone.utc) + timedelta(days=1),
    }
    tx_lock = threading.Lock()

    class _FakeSnap:
        exists = True

        def to_dict(self):
            return dict(state)

    class _FakeDocRef:
        def get(self, transaction=None):
            return _FakeSnap()

    class _FakeTx:
        def update(self, ref, updates):
            state.update(updates)

    class _FakeDB:
        def collection(self, name):
            return self

        def document(self, doc_id):
            return _FakeDocRef()

        def transaction(self):
            return _FakeTx()

    def _run_transactional(fn):
        def wrapper(tx):
            with tx_lock:
                return fn(tx)
        return wrapper

    monkeypatch.setattr("app.repositories.family_repository.get_firestore_client", lambda: _FakeDB())
    monkeypatch.setattr("app.repositories.family_repository.firestore.transactional", _run_transactional)

    with ThreadPoolExecutor(max_workers=10) as pool:
        list(pool.map(lambda _: FamilyRepository.increment_code_attempts("inv_1", max_attempts=5), range(12)))

    assert state["code_attempts"] == 5
    assert state["status"] == "locked"


def test_def_007_shared_rate_limit_across_multiple_limiter_instances(_shared_store):
    worker_a = RateLimiter()
    worker_b = RateLimiter()

    worker_a.enforce(bucket="ai_chat", subject="u1", max_requests=2, window_seconds=60)
    worker_b.enforce(bucket="ai_chat", subject="u1", max_requests=2, window_seconds=60)
    with pytest.raises(HTTPException) as exc:
        worker_a.enforce(bucket="ai_chat", subject="u1", max_requests=2, window_seconds=60)
    assert exc.value.status_code == 429
    assert int(exc.value.headers["Retry-After"]) >= 1


def test_def_007_storage_failure_fails_closed_with_503():
    limiter = RateLimiter(store=_FailingStore())
    with pytest.raises(HTTPException) as exc:
        limiter.enforce(bucket="ai_chat", subject="u1", max_requests=5, window_seconds=60)
    assert exc.value.status_code == 503
    assert exc.value.headers.get("Retry-After") == "5"


def test_def_007_spoofed_forwarded_for_ignored_unless_trusted(monkeypatch):
    req = SimpleNamespace(
        client=SimpleNamespace(host="203.0.113.9"),
        headers={"x-forwarded-for": "1.2.3.4, 198.51.100.7, 10.0.0.1"},
    )
    monkeypatch.setattr(settings, "TRUST_PROXY_HEADERS", False)
    monkeypatch.setattr(settings, "TRUSTED_PROXY_COUNT", 0)
    assert resolve_client_ip(req) == "203.0.113.9"

    monkeypatch.setattr(settings, "TRUST_PROXY_HEADERS", True)
    monkeypatch.setattr(settings, "TRUSTED_PROXY_COUNT", 1)
    assert resolve_client_ip(req) == "10.0.0.1"

    monkeypatch.setattr(settings, "TRUSTED_PROXY_COUNT", 2)
    assert resolve_client_ip(req) == "198.51.100.7"


def test_def_005_def_007_invite_claim_endpoint_rate_limited(monkeypatch):
    app = FastAPI()
    app.include_router(families.router, prefix="/api/v1")
    client = TestClient(app)
    monkeypatch.setattr(settings, "INVITE_CLAIM_RATE_LIMIT_MAX_REQUESTS", 2)
    monkeypatch.setattr(settings, "INVITE_CLAIM_RATE_LIMIT_WINDOW_SECONDS", 60)
    monkeypatch.setattr(FamilyRepository, "get_pending_invitation_by_email", staticmethod(lambda _: None))

    payload = {"email": "dad@example.test", "invite_code": "123456", "password": "StrongPassword123"}
    assert client.post("/api/v1/families/invitations/claim", json=payload).status_code == 400
    assert client.post("/api/v1/families/invitations/claim", json=payload).status_code == 400
    blocked = client.post("/api/v1/families/invitations/claim", json=payload)
    assert blocked.status_code == 429
    assert int(blocked.headers["Retry-After"]) >= 1
