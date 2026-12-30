# MomCare AI — Performance & Reliability Report

## 1. Measured Results (Available in Isolated Environment)

| Measurement | Result | Environment | Notes |
|---|---|---|---|
| Existing backend pytest suite (176 tests) | **4.48 s** | Local Windows, Python 3.14.3 (mocked) | Fast unit/API execution |
| Independent backend audit suite (56 tests) | **1.87 s** | Local Windows, Python 3.14.3 (mocked) | Fast isolated verification |
| App startup time (Android) | **BLOCKED** | No device / Flutter hung in sandbox | Must measure on physical device |
| Screen rendering / frame times | **BLOCKED** | No device / Flutter hung in sandbox | Must measure on physical device |
| Live API latency (p50/p95/p99) | **BLOCKED** | No network in sandbox | Requires approved staging env |
| Live AI response latency | **BLOCKED** | No network / quota in sandbox | 20s chat timeout, 35s report JSON timeout |
| File upload/download duration | **BLOCKED** | No live Supabase in sandbox | 20 MB attachment limit, 20s httpx timeout |
| Memory / CPU under load | **BLOCKED** | Load testing requires approved isolated env | Not executed |

## 2. Static Architecture Scalability & Reliability Findings
1. **Render Free Plan (`render.yaml`):** Configured with `plan: free` — subject to sleep/cold starts (30–60s+) and no SLA, unacceptable for healthcare production availability.
2. **Worker-Local Rate Limiting (`backend/Dockerfile`):** `--workers 2` splits in-memory AI rate limit counters across processes.
3. **Synchronous `httpx.Client` & `ThreadPoolExecutor`:** `AIService._call_gemini` spawns a fresh `ThreadPoolExecutor(max_workers=1)` per request (`shutdown(wait=False)`) — under high concurrency, timed-out threads continue running and accumulate memory/threads until upstream finishes.
4. **Synchronous Storage Calls inside `async` Endpoints:** `HealthRecordService.upload_attachment` is `async` but calls blocking `StorageService.upload_attachment()` (`httpx.Client`), which can block the worker event loop during slow 20 MB uploads.
5. **Memory Photo Cleanup Outside Transaction (`care.py:203-204`):** Transient Supabase delete failures leave orphaned retired photos until account deletion.
6. **Non-atomic Invite Code Attempts (`family_service.py:321-330`):** Check-then-increment allows race conditions under concurrent requests.
