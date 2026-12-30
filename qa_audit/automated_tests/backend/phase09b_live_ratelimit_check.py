"""Opt-in live Firestore fixed-slot rate-limiter check (Phase 09B).

Does NOT call Gemini or touch real user records. Creates and cleans up only
dedicated ``qa_phase09b_*`` documents inside ``rate_limits``.

Run locally from repo root:
    $env:PYTHONPATH='backend'
    backend\.venv\Scripts\python.exe qa_audit\automated_tests\backend\phase09b_live_ratelimit_check.py
"""

from __future__ import annotations

import time
import uuid
from concurrent.futures import ThreadPoolExecutor

from app.core.rate_limiter import COLLECTION_NAME, FirestoreRateLimitStore, hash_subject
from app.services.firebase import get_firestore_client, initialize_firebase


def main() -> int:
    initialize_firebase()
    db = get_firestore_client()
    store = FirestoreRateLimitStore(db_provider=lambda: db)
    doc_id = f"qa_phase09b_{hash_subject(uuid.uuid4().hex)}"
    ref = db.collection(COLLECTION_NAME).document(doc_id)

    try:
        # 1. Concurrency test in window 1 (limit=3 across 8 threads)
        with ThreadPoolExecutor(max_workers=8) as pool:
            results = list(pool.map(lambda _: store.hit(doc_id, 2, 3)[0], range(8)))
        assert results.count(True) == 3, f"Expected 3 allowed, got {results.count(True)}"
        assert results.count(False) == 5, f"Expected 5 blocked, got {results.count(False)}"

        snap1 = ref.get().to_dict() or {}
        assert snap1.get("count") == 3
        assert snap1.get("expires_at") is not None
        first_window = snap1.get("window_id")
        print(f"[PASS] Window 1 concurrency & timestamp check: window_id={first_window}, count=3")

        # 2. Wait for next 2s window and verify fixed-slot reuse resets count
        time.sleep(2.2)
        allowed, _ = store.hit(doc_id, 2, 3)
        assert allowed is True
        snap2 = ref.get().to_dict() or {}
        assert snap2.get("count") == 1
        assert snap2.get("window_id") > first_window
        print(f"[PASS] Window 2 reset & reuse check: window_id={snap2.get('window_id')}, count=1")
        return 0
    finally:
        ref.delete()
        print(f"[CLEANUP] Deleted synthetic rate_limits/{doc_id}")


if __name__ == "__main__":
    raise SystemExit(main())
