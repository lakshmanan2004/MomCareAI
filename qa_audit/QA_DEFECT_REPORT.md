# MomCare AI — Defect Report

## Summary by Severity
- **Critical:** 2 (`DEF-001`, `DEF-002`)
- **High:** 5 (`DEF-003` – `DEF-007`)
- **Medium:** 6 (`DEF-008` – `DEF-013`)
- **Low:** 4 (`DEF-014` – `DEF-017`)

---

### Critical Defects

#### DEF-001 — Release APK signed with debug keystore
- **Location:** `android/app/build.gradle.kts` (lines 42–46)
- **Impact:** Release artifacts cannot be published to Google Play and have no production signing security.
- **Recommendation:** Configure a secure release `signingConfig` backed by CI/local secret properties (never committed).

#### DEF-002 — Placeholder `applicationId` (`com.example.momcareai`)
- **Location:** `android/app/build.gradle.kts` (line 23)
- **Impact:** Google Play rejects `com.example.*` package IDs; changing later breaks Firebase app registration and installs.
- **Recommendation:** Finalize a unique reverse-domain package ID and re-register Firebase config before beta/production release.

---

### High Defects

#### DEF-003 — Unpinned backend dependencies & Python version drift
- **Location:** `backend/requirements.txt`, `backend/Dockerfile` (`python:3.12-slim` vs local Python `3.14.3`)
- **Impact:** Non-reproducible builds, silent breaking upgrades, and potential runtime incompatibilities between dev and production containers.
- **Recommendation:** Pin exact versions (e.g., `pip-compile` / `uv.lock`) and align Docker, CI, and local Python versions.

#### DEF-004 — Baby Development mismatches & non-monotonic fetal growth formulas
- **Location:** `lib/features/mom/baby/baby_development_data.dart` (lines 198–244) vs `lib/core/data/pregnancy_calculations.dart` (lines 80–93)
- **Impact:** Weeks 12, 16, 20, 28, 32, and 36 show conflicting size comparisons (e.g. Week 12 Peach vs Plum, Week 16 Sweet pepper vs Avocado, Week 20 Papaya vs Banana, Week 28 Cabbage vs Eggplant, Week 32 Cantaloupe vs Squash, Week 36 Honeydew vs Romaine). Worse, `_fallbackWeight` estimates Week 13–15 as ~90–150 g (2–3× typical clinical estimates) and **drops backward to ~100 g at Week 16**; `_fallbackLength` drops from ~15 cm (W15) to ~11.6 cm (W16).
- **Recommendation:** Consolidate onto one **clinician-reviewed** weekly reference table; remove divergent hardcoded math fallbacks.

#### DEF-005 — Invite-code claim enumerates emails & non-transactional attempt counter
- **Location:** `backend/app/services/family_service.py` (lines 308–335), `backend/app/api/v1/endpoints/families.py` (lines 146–154)
- **Impact:** Returns `404` when no invite exists vs `400` on wrong code (enables email probing). No IP-level rate limit. `code_attempts` is checked then incremented non-transactionally (concurrent requests can race past 5 attempts). Uses unsalted SHA-256 on a 6-digit code.
- **Recommendation:** Return a generic error for missing/wrong code, increment attempts inside a Firestore transaction, add IP rate limiting, and consider a longer alphanumeric code or HMAC with server pepper.

#### DEF-006 — Restricted `USE_EXACT_ALARM` permission in Android manifest
- **Location:** `android/app/src/main/AndroidManifest.xml` (line 14)
- **Impact:** Google Play restricts `USE_EXACT_ALARM` to alarm clock, timer, and calendar apps; pregnancy/health apps risk policy rejection.
- **Recommendation:** Remove `USE_EXACT_ALARM`; keep `SCHEDULE_EXACT_ALARM` with the existing `inexactAllowWhileIdle` fallback.

#### DEF-007 — In-memory AI rate limiter split across multiple workers
- **Location:** `backend/app/api/v1/endpoints/ai.py` (lines 42–73), `backend/Dockerfile` (`--workers 2`)
- **Impact:** Each worker maintains an independent dictionary, doubling the effective rate limit and losing state on container restarts/cold starts.
- **Recommendation:** Back rate limiting with a shared store (Redis/Firestore counter) or enforce gateway-level rate limiting.

---

### Medium Defects

#### DEF-008 — Non-boolean `DEBUG` env var crashes backend startup
- **Location:** `backend/app/core/config.py` (line 10)
- **Impact:** On Windows hosts where `DEBUG=WARN` exists in the environment, `Settings()` fails with `pydantic_core.ValidationError` (`bool_parsing`). Reproduced in this audit (`QA-CFG-002`).
- **Recommendation:** Parse `DEBUG` defensively or treat unrecognized strings as `False` with a warning.

#### DEF-009 — Unbounded extreme past-due gestational age
- **Location:** `backend/app/services/pregnancy_service.py` (lines 21–36)
- **Impact:** An EDD years in the past silently returns `gestational_days > 1000` / `pregnancy_week > 140` (`QA-PREG-007`).
- **Recommendation:** Flag overdue pregnancies beyond 42–45 weeks and prompt the user to confirm delivery or update dates.

#### DEF-010 — AI context drops user timezone offset
- **Location:** `backend/app/services/ai_service.py` (line 73)
- **Impact:** Calls `PregnancyService.get_profile(..., {"uid": ..., "role": ...})` with default UTC `offset=0`. Between 00:00 and 05:30 IST, AI sees yesterday's pregnancy day/countdown vs the dashboard (`QA-PREG-008`).
- **Recommendation:** Accept and validate `utc_offset` on AI endpoints (matching dashboard/pregnancy endpoints).

#### DEF-011 — `POST /api/v1/ai/conversations/record-summary` has no rate limit
- **Location:** `backend/app/api/v1/endpoints/ai.py` (line 109)
- **Impact:** Authenticated users can spam arbitrary message writes (up to 10 KB per call) into Firestore without triggering `_enforce_rate_limit` (`QA-AI-006`).
- **Recommendation:** Apply `_enforce_rate_limit` and enforce per-conversation message caps.

#### DEF-012 — Supabase storage config allows plain `http://`
- **Location:** `backend/app/services/storage_service.py` (line 42)
- **Impact:** `_get_config()` allows `http://` URLs even when `APP_ENV=production` (`QA-STOR-004`).
- **Recommendation:** Require `https://` when `APP_ENV == "production"`.

#### DEF-013 — Potential orphaned Firebase Auth user during invite-code claim race
- **Location:** `backend/app/services/family_service.py` (lines 336–378)
- **Impact:** If `firebase_auth.create_user()` succeeds and `accept_invitation()` returns `None` (concurrent cancel/expiry), the newly created Auth user and Firestore profile are left orphaned.
- **Recommendation:** Delete the created Auth user / profile on failed `accept_invitation()`, or reserve the invitation atomically before user creation.

---

### Low Defects

- **DEF-014:** `backend/app/services/fcm_sender.py:50` triggers `DeprecationWarning: Message.token is deprecated. Use Message.fid instead.`
- **DEF-015:** `AIChatResponse` conversation payload returns internal Firebase `uid` (`response.conversation.uid`), slight unnecessary data exposure.
- **DEF-016:** `lib/core/notifications/firebase_messaging_service.dart:37` hardcodes `const platform = 'android';`.
- **DEF-017:** No `FirebaseMessaging.onBackgroundMessage` handler in `main.dart` (data-only FCM messages dropped when backgrounded); `render.yaml` uses `plan: free` (cold starts, no SLA); retired memory photos deleted outside Firestore transaction (`care.py:203-204`) may orphan on transient Supabase errors.
