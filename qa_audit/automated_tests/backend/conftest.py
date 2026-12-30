"""Shared isolated fake rate-limit store for independent QA backend tests."""

from __future__ import annotations

import math
import threading
import time

import pytest

from app.core.rate_limiter import RateLimitStore, set_rate_limit_backend_for_tests


class _FakeSharedRateLimitStore(RateLimitStore):
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._counts: dict[str, int] = {}

    def clear(self) -> None:
        with self._lock:
            self._counts.clear()

    def hit(self, doc_id: str, window_seconds: int, max_requests: int) -> tuple[bool, int]:
        window_id = int(time.time() // window_seconds)
        retry_after = max(1, math.ceil(((window_id + 1) * window_seconds) - time.time()))
        key = f"{doc_id}_{window_id}"
        with self._lock:
            count = self._counts.get(key, 0)
            if count >= max_requests:
                return False, retry_after
            self._counts[key] = count + 1
            return True, retry_after


@pytest.fixture(autouse=True)
def _isolated_qa_rate_limit_store():
    store = _FakeSharedRateLimitStore()
    set_rate_limit_backend_for_tests(store)
    yield store
    store.clear()
    set_rate_limit_backend_for_tests(None)
