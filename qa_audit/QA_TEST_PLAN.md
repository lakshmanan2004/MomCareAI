# MomCare AI — Independent QA Test Plan

## 1. Objectives & Scope
Independently validate functional correctness, authentication/authorization, pregnancy calculations, family collaboration, file storage security, AI safety guardrails, notification privacy, build readiness, and production deployment controls across MomCare AI without altering production code or accessing real user data.

## 2. Test Environments & Limitations

| Layer | Environment | Status | Notes |
|---|---|---|---|
| Backend unit & API tests | Local Python 3.14.3 venv + pytest 9.2.0 + FastAPI TestClient (mocked Firebase/Gemini/Supabase) | **EXECUTED** | Required `$env:DEBUG='false'` override |
| Flutter CLI / widget tests | `C:\src\flutter\bin\flutter.bat` | **BLOCKED** | Hung inside sandbox on `--version`, `analyze`, `test` |
| Static security scanners | `bandit`, `pip-audit`, `gitleaks` | **BLOCKED** | Not installed in environment |
| Coverage tooling | `pytest-cov` / `flutter test --coverage` | **BLOCKED** | Not installed / Flutter hung |
| Live Firebase / Supabase / Gemini | Cloud sandboxes | **BLOCKED** | No network access / no approved live quota |
| Android APK / Device / Emulator | Gradle + `adb` | **BLOCKED** | `adb` not on PATH; Flutter hung in sandbox |

## 3. Audit Phases & Test Strategy
- **Phase 01 (Repo & Architecture):** Read-only inspection of `lib/`, `backend/app/`, `firebase/firestore.rules`, `android/`, `Dockerfile`, `render.yaml`, `.gitignore`.
- **Phase 02–03 (Functional & Auth/RBAC):** Existing 176 backend tests + independent anonymous 401 checks, RBAC cross-role checks, deletion `auth_time` freshness check.
- **Phase 04 (Pregnancy & Healthcare Logic):** LMP+280, leap year (2028), trimester boundaries, invalid/future/extreme dates, AI timezone offset check, baby size/weight curve comparison.
- **Phase 05 (Family Collaboration):** Transactional linking, 3-actor isolation (existing suite) + invite-code enumeration & max-attempt lockout checks.
- **Phase 06 (API & DB):** Security headers, production config guardrails, `DEBUG` env parsing fragility, CORS.
- **Phase 07 (File Storage):** Path traversal, valid paths, magic-byte validation, MIME mismatch, empty/oversized checks, Supabase URL scheme check.
- **Phase 08 (AI Safety & Reliability):** Deterministic prompt guardrails, missing-context anti-hallucination, postpartum stage injection, role validation, chat rate limit, `record-summary` rate-limit bypass characterization.
- **Phase 09 (Notifications):** Privacy-safe title/body bounds, category allowlist, manifest permission audit, FCM foreground/background/terminated handler review.
- **Phase 10–14 (Security, UI/UX, Perf, E2E, Build):** Code audit completed; live/device/load runs explicitly recorded as `BLOCKED`.

## 4. Mandatory Rules Applied
- Zero modifications to application source code, UI, DB schema, or `.env`.
- Zero secrets, API keys, tokens, or real user data placed in any report.
- Mocked tests strictly separated from live integration tests.
- All new automated tests stored under `qa_audit/automated_tests/`.
