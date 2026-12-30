"""Regression tests for Phase 09B: fixed-slot Firestore rate limiter reuse."""

from __future__ import annotations

import threading
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

import pytest
from fastapi import HTTPException

from app.core.rate_limiter import (
    COLLECTION_NAME,
    FirestoreRateLimitStore,
    RateLimiter,
    hash_subject,
)


class _FakeFirestoreDB:
    """Thread-safe fake Firestore verifying exact document count and transactions."""

    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.docs: dict[str, dict] = {}
        self._collection_name: str | None = None

    def collection(self, name: str):
        self._collection_name = name
        return self

    def document(self, doc_id: str):
        db = self

        class _Snap:
            def __init__(self, payload):
                self.exists = payload is not None
                self._payload = payload

            def to_dict(self):
                return dict(self._payload) if self._payload is not None else None

        class _Ref:
            def get(self, transaction=None):
                return _Snap(db.docs.get(doc_id))

        _Ref.doc_id = doc_id
        return _Ref()

    def transaction(self):
        db = self

        class _Tx:
            def set(self, ref, data):
                db.docs[ref.doc_id] = dict(data)

        return _Tx()


def _install_fake_tx(monkeypatch, db: _FakeFirestoreDB):
    def _transactional(fn):
        def wrapper(tx):
            with db.lock:
                return fn(tx)
        return wrapper

    monkeypatch.setattr("app.core.rate_limiter.firestore.transactional", _transactional)


def test_phase09b_single_doc_reused_across_multiple_windows(monkeypatch):
    db = _FakeFirestoreDB()
    _install_fake_tx(monkeypatch, db)
    store = FirestoreRateLimitStore(db_provider=lambda: db)

    # Window 1: 1000..1059
    monkeypatch.setattr("app.core.rate_limiter.time.time", lambda: 1000.0)
    assert store.hit("ai_chat_subj1", 60, 2)[0] is True
    assert store.hit("ai_chat_subj1", 60, 2)[0] is True
    assert store.hit("ai_chat_subj1", 60, 2)[0] is False
    assert len(db.docs) == 1
    assert db.docs["ai_chat_subj1"]["count"] == 2
    assert isinstance(db.docs["ai_chat_subj1"]["expires_at"], datetime)
    assert db.docs["ai_chat_subj1"]["expires_at"].tzinfo == timezone.utc

    # Window 2: 1060..1119 (new window resets count, still only 1 document!)
    monkeypatch.setattr("app.core.rate_limiter.time.time", lambda: 1060.0)
    assert store.hit("ai_chat_subj1", 60, 2)[0] is True
    assert len(db.docs) == 1
    assert db.docs["ai_chat_subj1"]["count"] == 1
    assert db.docs["ai_chat_subj1"]["window_id"] == int(1060 // 60)


def test_phase09b_stale_window_cannot_reset_newer_window(monkeypatch):
    db = _FakeFirestoreDB()
    _install_fake_tx(monkeypatch, db)
    store = FirestoreRateLimitStore(db_provider=lambda: db)

    # Newer window reaches limit
    monkeypatch.setattr("app.core.rate_limiter.time.time", lambda: 1200.0)  # window_id=20
    assert store.hit("ai_chat_skew", 60, 2)[0] is True
    assert store.hit("ai_chat_skew", 60, 2)[0] is True

    # Stale/clock-skewed request from window_id=19 arrives
    monkeypatch.setattr("app.core.rate_limiter.time.time", lambda: 1140.0)
    allowed, retry_after = store.hit("ai_chat_skew", 60, 2)
    assert allowed is False
    assert retry_after >= 1
    assert db.docs["ai_chat_skew"]["window_id"] == 20
    assert db.docs["ai_chat_skew"]["count"] == 2


def test_phase09b_concurrent_requests_enforce_exact_limit(monkeypatch):
    db = _FakeFirestoreDB()
    _install_fake_tx(monkeypatch, db)
    store = FirestoreRateLimitStore(db_provider=lambda: db)
    monkeypatch.setattr("app.core.rate_limiter.time.time", lambda: 2000.0)

    with ThreadPoolExecutor(max_workers=12) as pool:
        results = list(pool.map(lambda _: store.hit("invite_claim_ip_h1", 60, 5)[0], range(20)))

    assert results.count(True) == 5
    assert results.count(False) == 15
    assert len(db.docs) == 1
    assert db.docs["invite_claim_ip_h1"]["count"] == 5


def test_phase09b_separate_subjects_and_buckets_isolated(monkeypatch):
    db = _FakeFirestoreDB()
    _install_fake_tx(monkeypatch, db)
    store = FirestoreRateLimitStore(db_provider=lambda: db)
    limiter = RateLimiter(store=store)
    monkeypatch.setattr("app.core.rate_limiter.time.time", lambda: 3000.0)

    limiter.enforce(bucket="ai_chat", subject="mom_a", max_requests=1, window_seconds=60)
    # Same user different bucket is isolated
    limiter.enforce(bucket="invite_claim_email", subject="mom_a", max_requests=1, window_seconds=60)
    # Different user same bucket is isolated
    limiter.enforce(bucket="ai_chat", subject="mom_b", max_requests=1, window_seconds=60)
    assert len(db.docs) == 3

    with pytest.raises(HTTPException) as exc:
        limiter.enforce(bucket="ai_chat", subject="mom_a", max_requests=1, window_seconds=60)
    assert exc.value.status_code == 429
    assert int(exc.value.headers["Retry-After"]) >= 1
    assert COLLECTION_NAME == "rate_limits"
    assert f"ai_chat_{hash_subject('mom_a')}" in db.docs
