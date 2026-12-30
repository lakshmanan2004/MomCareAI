"""Firestore-backed atomic fixed-window distributed rate limiter (DEF-007).

Design rationale:
- Avoids mandatory paid infrastructure (e.g. Redis) while remaining consistent
  across multiple Uvicorn workers and Render container instances/restarts.
- Stores only SHA-256 hashed bucket keys (never raw IPs, emails, or UIDs).
- Sets ``expires_at`` on every counter document so a Firestore TTL policy can
  reap expired windows automatically with zero unbounded growth.
- Fails closed (HTTP 503 with Retry-After) on Firestore errors rather than
  silently falling back to an ineffective per-process dictionary.
"""

from __future__ import annotations

import hashlib
import logging
import math
import time
from datetime import datetime, timedelta, timezone
from typing import Callable

from fastapi import HTTPException, Request, status
from google.cloud import firestore

from app.core.config import settings
from app.services.firebase import get_firestore_client

logger = logging.getLogger(__name__)

COLLECTION_NAME = "rate_limits"
_test_backend: "RateLimitStore | None" = None


def set_rate_limit_backend_for_tests(backend: "RateLimitStore | None") -> None:
    """Allow isolated unit tests to inject a shared fake store across instances."""
    global _test_backend
    _test_backend = backend


def reset_rate_limit_backend_for_tests() -> None:
    global _test_backend
    if _test_backend is not None and hasattr(_test_backend, "clear"):
        _test_backend.clear()


def hash_subject(subject: str) -> str:
    return hashlib.sha256(subject.strip().lower().encode("utf-8")).hexdigest()


def resolve_client_ip(request: Request) -> str:
    """Extract client IP without trusting arbitrary spoofed X-Forwarded-For headers.

    When ``TRUST_PROXY_HEADERS`` is False (default), always return the direct
    socket peer address. When enabled with ``TRUSTED_PROXY_COUNT >= 1``, select
    the hop at index ``-TRUSTED_PROXY_COUNT`` from ``X-Forwarded-For`` so
    client-prepended fake addresses on the left are ignored.
    """
    direct = request.client.host if request.client and request.client.host else "unknown"
    if not settings.TRUST_PROXY_HEADERS or settings.TRUSTED_PROXY_COUNT <= 0:
        return direct
    forwarded = request.headers.get("x-forwarded-for", "")
    if not forwarded:
        return direct
    hops = [part.strip() for part in forwarded.split(",") if part.strip()]
    if not hops:
        return direct
    idx = len(hops) - settings.TRUSTED_PROXY_COUNT
    if idx < 0:
        return hops[0]
    return hops[idx]


class RateLimitStore:
    """Minimal interface for atomic fixed-window counter increments."""

    def hit(self, doc_id: str, window_seconds: int, max_requests: int) -> tuple[bool, int]:
        raise NotImplementedError


class FirestoreRateLimitStore(RateLimitStore):
    """Atomic Firestore transaction counter store."""

    def __init__(self, db_provider: Callable[[], object] = get_firestore_client) -> None:
        self._db_provider = db_provider

    def hit(self, doc_id: str, window_seconds: int, max_requests: int) -> tuple[bool, int]:
        now_epoch = time.time()
        window_id = int(now_epoch // window_seconds)
        window_end = (window_id + 1) * window_seconds
        retry_after = max(1, math.ceil(window_end - now_epoch))
        # Phase 09B: Fixed-slot reuse — one stable document per (bucket, hashed_subject).
        # Avoids unbounded per-window document accumulation without requiring paid TTL.
        expires_at = datetime.fromtimestamp(window_end + window_seconds, tz=timezone.utc)

        db = self._db_provider()
        ref = db.collection(COLLECTION_NAME).document(doc_id)

        @firestore.transactional
        def _increment(tx):
            snap = ref.get(transaction=tx)
            data = snap.to_dict() if snap.exists else None
            stored_window_raw = (data or {}).get("window_id")
            stored_window = int(stored_window_raw) if stored_window_raw is not None else None
            stored_count = int((data or {}).get("count") or 0)

            if stored_window is None or window_id > stored_window:
                # Entering a newer window: reset atomically in the same document.
                tx.set(
                    ref,
                    {
                        "count": 1,
                        "window_id": window_id,
                        "expires_at": expires_at,
                    },
                )
                return True, retry_after

            if stored_window > window_id:
                # Clock-skew / stale request guard: never move a newer window backwards.
                if stored_count >= max_requests:
                    newer_end = (stored_window + 1) * window_seconds
                    newer_retry = max(1, math.ceil(newer_end - now_epoch))
                    return False, newer_retry
                tx.set(
                    ref,
                    {
                        "count": stored_count + 1,
                        "window_id": stored_window,
                        "expires_at": (data or {}).get("expires_at", expires_at),
                    },
                )
                return True, retry_after

            # Same window: enforce limit atomically.
            if stored_count >= max_requests:
                return False, retry_after
            tx.set(
                ref,
                {
                    "count": stored_count + 1,
                    "window_id": window_id,
                    "expires_at": expires_at,
                },
            )
            return True, retry_after

        return _increment(db.transaction())


class RateLimiter:
    """Public helper enforcing distributed per-bucket limits with Retry-After."""

    def __init__(self, store: RateLimitStore | None = None) -> None:
        self._store = store

    def _active_store(self) -> RateLimitStore:
        if self._store is not None:
            return self._store
        if _test_backend is not None:
            return _test_backend
        return FirestoreRateLimitStore()

    def enforce(
        self,
        *,
        bucket: str,
        subject: str,
        max_requests: int,
        window_seconds: int,
        detail: str = "Too many requests. Please wait a moment and try again.",
    ) -> None:
        safe_max = max(1, int(max_requests))
        safe_window = max(1, int(window_seconds))
        doc_id = f"{bucket}_{hash_subject(subject)}"

        try:
            allowed, retry_after = self._active_store().hit(doc_id, safe_window, safe_max)
        except Exception as exc:
            logger.error(
                "Rate limiter storage failure (bucket=%s, type=%s)",
                bucket,
                type(exc).__name__,
            )
            # Fail closed: never silently fall back to an ineffective per-process limiter.
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Service temporarily unavailable. Please try again shortly.",
                headers={"Retry-After": "5"},
            ) from exc

        if not allowed:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail=detail,
                headers={"Retry-After": str(retry_after)},
            )
