# MomCare AI — QA Executive Summary

**Audit Date:** 2026-12-30  
**Audit Type:** Independent Automated Testing & Production Readiness Audit  
**Application:** MomCare AI (Flutter/Dart Android + Python/FastAPI Backend)  
**Final Verdict:** **NO-GO** (Production deployment blocked by critical release-signing, dependency-reproducibility, clinical-content, and live/device verification gates)

---

## 1. Key Findings at a Glance

MomCare AI has a **well-structured, security-conscious backend architecture** with strong deny-by-default Firestore rules, strict RBAC, transactional family linking, magic-byte file upload validation, privacy-safe FCM limits, and explicit AI medical guardrails. All **176 existing backend tests** and **56 independent backend audit tests** passed in mocked/isolated mode.

However, the application is **NOT ready for public production release** due to:
1. **Release signing & package ID:** Android release builds are signed with debug keys and still use `com.example.momcareai` (`android/app/build.gradle.kts`).
2. **Unpinned backend dependencies & Python drift:** `backend/requirements.txt` pins no versions; Dockerfile targets Python 3.12 while local venv runs Python 3.14.3.
3. **Baby development data & clinical content issues:** Six weekly milestones in `baby_development_data.dart` disagree with `pregnancy_calculations.dart`, and fallback fetal weight/length formulas produce **non-monotonic drops at week 16** and **2–3× overestimated weights in weeks 13–15**.
4. **Rate limiting & abuse gaps:** AI rate limiting is in-memory per process (split across `uvicorn --workers 2`), `POST /api/v1/ai/conversations/record-summary` lacks rate limiting, and `POST /api/v1/families/invitations/claim` lacks IP rate limiting and enumerates pending invitation emails (`404` vs `400`).
5. **Play Store permission blocker:** `USE_EXACT_ALARM` in `AndroidManifest.xml` is restricted to alarm/calendar apps and risks store rejection.
6. **Unverified gates (BLOCKED):** Flutter CLI analysis/tests/APK build hung inside this isolated sandbox; live Firebase/Supabase/Gemini/FCM device delivery, physical-device UI/accessibility, and clinical review remain unverified in this independent run.

---

## 2. Quantitative Summary

| Metric | Value | Notes |
|---|---:|---|
| Discovered Application Modules | **32** | 30 requested + `Baby Names` + `Doctor Questions` |
| Backend Automated Tests (Existing) | **176 passed / 0 failed** | Mocked/isolated (`$env:DEBUG='false'`); 1 deprecation warning |
| Backend Audit Tests (Independent) | **56 passed / 0 failed** | Includes defect characterization tests |
| Flutter Automated Tests (Independent) | **6 written (BLOCKED)** | Flutter CLI hung in sandbox; queued for local terminal |
| Live Integration / Device Tests | **BLOCKED** | No network/device/approved live quota in sandbox |
| Critical Defects | **2** | `DEF-001` (Debug release signing), `DEF-002` (Placeholder `applicationId`) |
| High Defects | **5** | `DEF-003`..`DEF-007` (unpinned deps, baby data mismatch/non-monotonic, invite enum/race, `USE_EXACT_ALARM`, in-memory rate limit) |
| Medium Defects | **6** | `DEF-008`..`DEF-013` (`DEBUG=WARN` crash, unbounded EDD, AI UTC offset drop, unthrottled `record-summary`, HTTP Supabase URL, orphan Auth user on invite race) |
| Low Defects | **4** | `DEF-014`..`DEF-017` (`fcm_sender.py` deprecation, `uid` in AI response, hardcoded `'android'` platform, Render free tier/no background FCM handler) |
| Measured Backend Code Coverage | **NOT RUN** | `pytest-cov` not installed in venv |

---

## 3. Verdict & Top Release Gates

**Verdict: `NO-GO`**

Before re-evaluating for **CONDITIONAL GO** or **GO**, complete:
1. Configure real Android release keystore signing and a production `applicationId`.
2. Pin `backend/requirements.txt` (lockfile/hashes) and align Python runtime version between CI/local/Docker.
3. Reconcile `baby_development_data.dart` vs `pregnancy_calculations.dart` and complete **qualified clinical review** of all pregnancy/postpartum/nutrition content.
4. Remove `USE_EXACT_ALARM` (rely on `SCHEDULE_EXACT_ALARM` + existing inexact fallback).
5. Remediate rate-limit, invite-code enumeration/transaction, `DEBUG` env parsing, and AI timezone-offset defects.
6. Execute Flutter test/analyze/APK build, security scanners (`bandit`, `pip-audit`, `gitleaks`), live 3-account E2E journeys, FCM remote push delivery, and accessibility audit on a physical Android device.
