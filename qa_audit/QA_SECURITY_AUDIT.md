# MomCare AI — Security & Privacy Audit

**Standards Referenced:** OWASP Mobile Security & API Security Top 10, India DPDP Act 2023 (assessment notes only — not a legal compliance certification).  
**Secret Hygiene:** Zero API keys, tokens, or credentials were printed or included in this report.

## 1. Verified Strong Security Controls
- **Firestore Deny-by-Default Rules** (`firebase/firestore.rules`): `allow read, write: if false;` on `/{document=**}`. All reads/writes flow through the FastAPI backend using Firebase Admin SDK.
- **No Committed Secrets:** `git ls-files` confirmed `backend/.env`, `android/app/google-services.json`, and `backend/secrets/firebase-service-account.json` are **NOT tracked by Git**.
- **Token Verification & Revocation:** `auth.verify_id_token(..., check_revoked=True, clock_skew_seconds=10)` (`backend/app/core/security.py:39`). Pending-deletion accounts are blocked (`403`).
- **RBAC Enforcement:** Verified 15 protected endpoints return `401` when anonymous and `403` across Mom/Dad roles (`QA-AUTH-001`, `003`, `004`).
- **Recent Auth for Account Deletion:** `delete_account` and `retry_account_deletion` require `auth_time` within 300 seconds (`users.py:92`).
- **Secure Client Storage:** `LocalAuthTokenStorage` uses `FlutterSecureStorage` and migrates/removes legacy temp JSON files (`lib/core/security/token_storage.dart`).
- **Android Hardening:** `allowBackup="false"`, `usesCleartextTraffic="false"`, and notification receivers set `android:exported="false"`. Release `AppConfig.apiBaseUrl` throws `StateError` if non-HTTPS.
- **File Upload Protection:** Strict storage-path regex (`StorageService.validate_storage_path`), magic-byte detection (PDF/JPEG/PNG/WEBP), MIME mismatch rejection, 20 MB cap, filename sanitization, avatar PNG header/IEND/320px/512KB checks, `X-Content-Type-Options: nosniff`, `Cache-Control: no-store`.
- **Security Headers:** `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, and `HSTS` when `APP_ENV=production`.
- **Lock-screen Notification Privacy:** `fcm_sender.py` limits title ≤ 80 chars, body ≤ 160 chars, category allowlist, and honors user notification preferences.
- **Notification Dot-Injection Prevented:** `PATCH /notifications` verifies submitted `ids` are a subset of the caller's own inbox IDs before updating `notification_state.<key>`.

## 2. Security Findings Requiring Remediation
| ID | Severity | Finding | Location |
|---|---|---|---|
| DEF-001 | Critical | Release APK signed with debug keystore | `android/app/build.gradle.kts:45` |
| DEF-002 | Critical | Placeholder `applicationId` (`com.example.momcareai`) | `android/app/build.gradle.kts:23` |
| DEF-003 | High | Unpinned backend dependencies (`requirements.txt`) | `backend/requirements.txt` |
| DEF-005 | High | Invite-code claim enumerates emails (`404` vs `400`), non-transactional attempt counter, no IP rate limit, unsalted SHA-256 on 6-digit code | `backend/app/services/family_service.py:308` |
| DEF-007 | High | In-memory AI rate limiter split across `--workers 2` | `backend/app/api/v1/endpoints/ai.py:42` |
| DEF-011 | Medium | `POST /ai/conversations/record-summary` lacks rate limiting | `backend/app/api/v1/endpoints/ai.py:109` |
| DEF-012 | Medium | Supabase storage config accepts `http://` | `backend/app/services/storage_service.py:42` |
| DEF-013 | Medium | Orphan Firebase Auth user possible on concurrent invite-claim race | `backend/app/services/family_service.py:336` |
| DEF-015 | Low | Internal Firebase `uid` returned inside AI conversation response | `backend/app/schemas/ai.py` |

## 3. Dependency & Secret Scanners
- `bandit`, `pip-audit`, and `gitleaks` are **not installed** in this environment -> **BLOCKED**. Run them in CI or local dev environment before release.

## 4. DPDP / Healthcare Privacy Readiness Notes (Non-Legal Assessment)
- **Strengths:** Explicit Mom consent toggles for Dad sharing, account deletion endpoint with recent-auth check, `no-store` caching on sensitive health/avatar/dashboard responses, minimal lock-screen notification text.
- **Gaps to Verify Manually:** Published privacy policy & consent notice (English/Tamil), Data Protection Officer / grievance redressal contact, explicit Supabase bucket private-policy audit (cannot inspect live Supabase from sandbox), documented data-retention & deletion SLA across Firestore/Supabase/backups, and formal legal DPDP review.
