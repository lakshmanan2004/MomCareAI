# MomCare AI — Coverage Report

## 1. Automated Test Execution Summary

| Test Suite | Executed | Passed | Failed | Blocked | Notes |
|---|---:|---:|---:|---:|---|
| Backend existing (`backend/tests/`, 26 files) | 176 | 176 | 0 | 0 | Mocked/isolated; required `$env:DEBUG='false'`; 1 warning |
| Backend independent QA (`qa_audit/automated_tests/backend/`) | 56 | 56 | 0 | 0 | Includes defect characterization tests |
| Flutter existing (`test/`, 35 files) | 0 | 0 | 0 | 35 files | Flutter CLI hung in sandbox |
| Flutter independent QA (`qa_audit/automated_tests/flutter/`) | 0 | 0 | 0 | 6 tests | Written & ready for local terminal |
| Live E2E (`backend/tests/phase2_live.py`) | 0 | 0 | 0 | 1 suite | Requires approved live synthetic run |
| Device / FCM / Accessibility | 0 | 0 | 0 | All | Requires physical Android device |

*Note: `PROJECT_STATUS.md` records a historical Flutter pass of 179 tests on 2026-12-18; those are NOT counted as passed here because they were not independently executed in this audit session.*

## 2. Measured Code Coverage
- **Backend line/branch coverage:** **NOT RUN** (`pytest-cov` is not installed in `backend/.venv`).
- **Flutter line/branch coverage:** **NOT RUN** (Flutter CLI hung in sandbox).

To measure once in your local terminal (with `pytest-cov` installed in an isolated dev tool env):
```powershell
$env:DEBUG='false'
backend\.venv\Scripts\python.exe -m pytest backend\tests qa_audit\automated_tests\backend --cov=backend/app --cov-report=term-missing
flutter test --coverage --no-pub
```

## 3. Functional Area Coverage Matrix
- **Well-covered (mocked backend):** Auth/RBAC, account deletion, logout, family ownership, invite code claim, pregnancy dates, sharing revocation, health records/vitals CRUD & attachments, standalone reminders, appointments/dashboards, family tasks lifecycle, CareSync revisions, device tokens, FCM sender preferences, AI prompt/error/repo tests.
- **Gap areas (no automated live/device coverage in this run):**
  - Actual Flutter widget rendering, responsiveness, overflow, keyboard, text scaling, screen reader (`Semantics`)
  - Tamil (`ta`) translation completeness & font rendering
  - Live Supabase private-bucket RLS policies
  - Live Gemini safety/hallucination evaluation
  - Physical Android notification delivery (foreground/background/terminated), reboot recovery, timezone shift
  - End-to-end release-signed APK installation and smoke test
