"""Shared isolated test fixtures for mocked backend tests."""

from __future__ import annotations

import math
import threading
import time

import pytest

from app.core.rate_limiter import RateLimitStore, set_rate_limit_backend_for_tests


class FakeSharedRateLimitStore(RateLimitStore):
    """Thread-safe fake simulating shared Firestore rate-limit storage in tests."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._counters: dict[str, tuple[int, float]] = {}

    def clear(self) -> None:
        with self._lock:
            self._counters.clear()

    def hit(self, doc_id: str, window_seconds: int, max_requests: int) -> tuple[bool, int]:
        now = time.time()
        window_id = int(now // window_seconds)
        window_end = (window_id + 1) * window_seconds
        retry_after = max(1, math.ceil(window_end - now))
        key = f"{doc_id}_{window_id}"
        with self._lock:
            count, _ = self._counters.get(key, (0, window_end))
            if count >= max_requests:
                return False, retry_after
            self._counters[key] = (count + 1, window_end)
            return True, retry_after


@pytest.fixture(autouse=True)
def _isolated_rate_limit_store():
    store = FakeSharedRateLimitStore()
    set_rate_limit_backend_for_tests(store)
    yield store
    store.clear()
    set_rate_limit_backend_for_tests(None)
