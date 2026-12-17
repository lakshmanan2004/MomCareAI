# MomCare AI Project Status

Last updated: 2026-12-17

## 30-module audit snapshot (2026-12-17)

This table is a code and automated-test audit. “PARTIALLY WORKING” means the UI exists and some behavior is covered, while live integration, persistence, or complete workflow evidence is missing. It does not imply a live end-to-end pass. No production data was changed for this audit.

| # | Module | Frontend | Backend | Database | Functional testing | Security | Issues found / remaining | Issues fixed | Status |
|---:|---|---|---|---|---|---|---|---|---|
| 1 | Splash | Implemented | N/A | Local onboarding state | Widget/navigation tests | N/A | Full device startup evidence is prior status only | N/A | PARTIALLY WORKING |
| 2 | Onboarding welcome | Implemented | N/A | Local persistence | Widget tests | N/A | Device lifecycle not rechecked | N/A | PARTIALLY WORKING |
| 3 | Language selection | Implemented | N/A | Local preference | Localization tests | N/A | Complete translation coverage not verified | N/A | PARTIALLY WORKING |
| 4 | Login | Firebase gateway + API | Firebase verification API | Firebase Auth | Auth mocked tests; live account tests in prior status | Secure token storage; server verification | Full fresh journey not repeated | Account-switch/session cleanup fixes present | PARTIALLY WORKING |
| 5 | Sign up | Firebase gateway | Firebase Auth | Firebase Auth | Auth tests | Server validation | Live registration not repeated | Session cleanup fixes present | PARTIALLY WORKING |
| 6 | Email verification | Firebase/backend status routes | Implemented | Firebase Auth | Mocked coverage | Token protected | Live expiry/email delivery not verified | N/A | PARTIALLY WORKING |
| 7 | Role selection | Implemented | Profile API | Firestore profile | Widget tests | Backend profile authorization | Full role change constraints not demonstrated | N/A | PARTIALLY WORKING |
| 8 | Mom profile setup | Backend repository | Profile CRUD | Firestore | Backend integration mocks | Authenticated API | Live profile CRUD not repeated | Account scoped | PARTIALLY WORKING |
| 9 | Pregnancy information setup | Backend repository | Pregnancy CRUD | Firestore | Widget and mock integration tests | Family scoped | Date-boundary clinical validation/live persistence incomplete | N/A | PARTIALLY WORKING |
| 10 | Dad profile setup | Backend/API path | Profile API | Firestore | Widget/backend mocks | Authenticated API | Live profile CRUD not repeated | N/A | PARTIALLY WORKING |
| 11 | Family linking / invitation | Implemented; simulation controls remain | Create/accept family endpoints | Firestore | Mock tests | Ownership checks present | Reject/expire/duplicate lifecycle and live linking incomplete | N/A | PARTIALLY WORKING |
| 12 | Mom dashboard | Sample preview fallback | Dashboard endpoint exists | Firestore data available | Widget tests | Endpoint auth | Dashboard reads sample fallback; not fully live-bound | N/A | PARTIALLY WORKING |
| 13 | Dad dashboard | Sample data source | Dashboard endpoint exists | Firestore data available | Widget tests | Endpoint auth | Dashboard still displays local sample data | N/A | PARTIALLY WORKING |
| 14 | Baby development | Educational/local content | None identified | N/A | Widget tests | N/A | Stage content marked placeholder; clinical review needed | N/A | PARTIALLY WORKING |
| 15 | Pregnancy tracker | Vitals backend wired | Vitals CRUD | Firestore | Mock tests; prior live Mom persistence | Owner scoped | Stage/progression live validation not repeated | Account isolation remediation | PARTIALLY WORKING |
| 16 | Health records | Backend CRUD + attachments | CRUD/list/detail/upload/download/delete | Firestore + Supabase | Mock tests; prior live attachment and isolation checks | Ownership and sharing authorization tested | Live current session not repeated | Account response fencing and Dad read-only authorization | PARTIALLY WORKING |
| 17 | Nutrition & wellness | Static recommendations/sample ideas | None identified | Local/static | Widget tests | N/A | Not individualized or clinically validated | N/A | PARTIALLY WORKING |
| 18 | Appointments | UI present | No appointment routes identified | Local/store | Widget tests | N/A | No durable backend integration identified | N/A | NOT IMPLEMENTED |
| 19 | Reminders | UI present | No reminder routes identified | Local/store | Widget tests | N/A | Scheduled/push delivery not identified | N/A | NOT IMPLEMENTED |
| 20 | AI assistant | Backend Mom/Dad clients | Gemini chat/history routes | Firestore conversation history | Mock tests | Server key, permission-checked context, rate limit | Live Gemini configuration/provider behavior not checked | Context trust fixes present | PARTIALLY WORKING |
| 21 | Family sharing | Permission UI + API client | Sharing get/patch | Firestore | Mock tests | Permission-checked backend | Live consent-enabled sharing not verified | Dad health read access enforced server-side | PARTIALLY WORKING |
| 22 | Dad tasks | Local task UI | No task endpoints identified | Local/sample | Widget tests | N/A | Cross-role task persistence and notifications missing | N/A | NOT IMPLEMENTED |
| 23 | Memories & checklist | Local stores/sample | No endpoints identified | Local/in-memory | Widget tests | Account cleanup registered | Durable sync and multi-device behavior missing | Account cleanup | PARTIALLY WORKING |
| 24 | Delivery preparation | Local store | No endpoints identified | Local/in-memory | Widget tests | Account cleanup registered | Durable sync/multi-device behavior missing | Account cleanup | PARTIALLY WORKING |
| 25 | Postpartum dashboard | Local store; sample vaccination records | No postpartum endpoints identified | Local/in-memory | Widget tests | Account cleanup registered | Persisted transition/history missing; sample vaccine data remains | Account cleanup | PARTIALLY WORKING |
| 26 | Profile | Profile API path | User CRUD | Firestore | Mock tests | Authenticated API | Full live edit/delete path not rechecked | Account cleanup | PARTIALLY WORKING |
| 27 | Settings | UI present | Partial logout API | Local preferences | Widget tests | Dad sign-out now ends session | Some settings remain local/simulated | Sign-out remediation present | PARTIALLY WORKING |
| 28 | Notifications | Local store/UI | No delivery endpoints identified | Local/in-memory | Widget tests | Account cleanup registered | Push, scheduling, deep links not identified | Account cleanup | NOT IMPLEMENTED |
| 29 | Privacy & security | Authenticated privacy preference loading/saving and real account controls | Authenticated preference, account deletion, and retry endpoints | Firestore user preferences; idempotent deletion request; owned data cleanup | Backend preference, family override, deletion retry and Flutter reauth/widget coverage | Family sharing override; ownership-scoped cleanup; stale preference response fencing | Live provider verification remains blocked; unsupported profile/notification consumers have no corresponding backend module yet | Replaced simulated sign-out/delete; recent-auth reauth and deletion retry; preference persistence and family-sharing enforcement | PARTIALLY WORKING |
| 30 | Polish/navigation | Router and tab navigation | N/A | Local onboarding state | Navigation/widget tests | Protected API paths covered in tests | Placeholder screens/routes remain; complete deep-link/device audit absent | N/A | PARTIALLY WORKING |

### Current-turn verification

| Check | Result |
|---|---|
| `flutter analyze --no-pub` | PASS: no issues found |
| `flutter test --no-pub --reporter=compact` | PASS: all 164 tests passed after Phase 1 privacy persistence and reauthentication regressions |
| `flutter test --no-pub --reporter=compact test/privacy_and_security_test.dart` | PASS: all 4 privacy/security widget tests passed after Phase 1 account-control changes |
| Backend `python -m pytest -q --tb=short` with `DEBUG=false` | PASS: all 120 tests passed after Phase 1 and initial Phase 2 changes |
| `git diff --check` | PASS: no whitespace errors; Git emitted only line-ending normalization warnings |
| Runtime/service checks | BLOCKED: `adb` is unavailable on PATH, so no emulator/device journey could run. Provider credentials are blank in `.env.example`; live Firebase, Gemini, Supabase, and email calls were not attempted. Earlier live checks are recorded separately above. |

### Aggregate and release assessment

- Modules audited: 30, by repository, endpoint, store, UI, and test inspection. No module earns PASS because the complete live workflow was not rerun.
- Issues identified: at least 12 confirmed integration gaps, including local sample dashboards, absent appointment/reminder/task/postpartum/notification backend APIs, simulation-only family invite actions, and simulated privacy deletion/sign-out UI.
- Issues fixed in this turn: Phase 1 implementation completed for persisted privacy preferences, family-sharing preference enforcement, reauthentication, typed deletion confirmation, deletion cleanup/retry, and local account cleanup. Initial Phase 2 work adds invitation expiry and rejection. Existing uncommitted remediation was retained.
- Open severity: High — remaining family unlinking and complete account-deletion lifecycle verification need additional work. Medium — core dashboard/sample fallbacks and family task/reminder/appointment persistence gaps; live external service checks unavailable. Low — placeholder educational/sample content and incomplete device/deep-link coverage.
- Missing integration/configuration: appointment, reminder, dad-task, notification delivery, memories, delivery, and postpartum persistence APIs are not identified. `.env` and Firebase local config files exist, but their values were deliberately not printed; secret validity and service connectivity remain unverified.
- Production readiness: NOT READY. Release signing/API environment, live service verification, privacy/account-deletion behavior, clinical validation, notification delivery, and the identified persistence gaps need resolution.
- Modified files this turn: `privacy_dashboard_screen.dart`, `security.py`, `users.py`, `privacy_and_security_test.dart`, `test_user_deletion.py`, and this status report. No migration, dependency, or production configuration change made.

### Phase 1 implementation status

- Implementation complete; live verification remains blocked and no live deletion was performed.
- Privacy controls now persist in the authenticated Firestore user profile. The account-level `family_sharing=false` preference overrides all family sharing grants in the central permission service. Profile visibility and notification preferences are persisted but currently have no backend consumer because those corresponding modules are not implemented.
- Deletion requires the existing checkbox and typed `DELETE`, and Firebase `auth_time` must be within five minutes. Stale authentication prompts for the account password, obtains a fresh Firebase ID token, verifies the UID matches the active session, then retries.
- User-owned health records, attachments, vitals, conversations, preferences, and profile are cleaned up. Family ownership follows transfer/archive/deactivation policy; pregnancy/family records are retained when shared. Cleanup is ordered before Firebase Auth deletion, failures remain retryable, and `/users/account/deletion/retry` supports recovery if the profile has already been removed.
- Missing profiles with a completed/failed deletion request cannot recreate accounts through the onboarding profile endpoint. Protected APIs reject missing or deletion-pending profiles. Logout still clears all registered account stores, and privacy preference loads/updates are generation-fenced against account switches.
- Phase 2 is now the active milestone. Family invitations receive a seven-day expiry and expired invitations are lazily marked; verified Dad accounts can reject their matching pending invitation. Safe unlinking, transactional duplicate/expiry coverage, duplicate invitation handling, and live Mom/Dad verification remain open.

This is a working engineering status, not a production-readiness declaration. Status values below use **COMPLETED**, **ONGOING**, and **PENDING** as defined in the handover. Mocked tests, automated tests, and live service/device checks are tracked separately.

## Current milestone: health account isolation

| Item | Status | Evidence / remaining work |
|---|---|---|
| Health Entry and Tracker use shared backend vitals | COMPLETED | Remediation widget tests cover create, edit, delete, shared store, and summary mapping. |
| Late Mom A family/profile response cannot repopulate the shared context | COMPLETED | `late profile load cannot repopulate family context after account reset` passes; family-context loads now use account-generation fencing. |
| Late Mom A health summary cannot overwrite the current account store | COMPLETED | `late health summary response cannot repopulate another account store` passes. Summary data source is now side-effect-free; screen checks account generation before applying readings. |
| Logout clears visible account state before remote revocation finishes | COMPLETED | Auth-flow regression test holds backend logout pending and checks current user and health state are already cleared. |
| Concurrent refresh cannot restore Mom A token after Mom B signs in | COMPLETED | Authenticated repository test delays Mom A refresh until Mom B is saved and verifies the new session remains active. |
| Session storage is process-shared and remembered sessions use platform secure storage | COMPLETED | Non-remembered multi-instance storage regression passes; remembered sessions use platform secure storage with one-time legacy-file migration. Live login has not exercised native secure storage yet. |
| Logout clears all instantiated account-scoped in-memory stores | COMPLETED | AuthController now clears registered singleton stores; regression verifies health data, family permissions, and a Mom A custom baby-name entry are removed before remote revocation completes. Memories, delivery, postpartum, notification, privacy, health, and family stores register their account cleanup callbacks. |
| Dad Portal sign-out actually ends the authenticated session | COMPLETED | Dad Settings now calls AuthController logout and clears the navigation stack after confirmation; widget regression covers the confirmed sign-out action. |
| Health records reject stale account responses | COMPLETED | Mocked account-generation tests cover in-flight responses and mounted screens. |
| Mom A -> logout -> Mom B live isolation | COMPLETED | On the configured Android emulator, Mom B did not see Mom A's synthetic 71.3 kg vital in Tracker or the synthetic attachment record in Health Records/Reports. User confirmed each screen check. |
| Attachment upload/download against live Supabase | COMPLETED | Mom A saved a health record with a synthetic PDF; user confirmed the record saved and Preview Attachment opened it. No patient data was used. |
| Pregnancy vitals persistence against live backend | COMPLETED | Mom A's synthetic 71.3 kg entry remained after logout and a fresh Mom A sign-in; user confirmed it remained in Tracker. |
| Dad-session isolation against live backend | COMPLETED | User confirmed Dad's Mom Updates -> Health showed neither Mom A synthetic test item. Generic preview UI is local sample content, not evidence of live sharing. |
| AI pregnancy context respects authenticated family permissions | COMPLETED | Chat endpoint now replaces client-supplied pregnancy week with backend-derived profile progress. Dad context uses the existing permission-checked pregnancy service; denied or missing profiles produce no pregnancy context. Regression tests cover spoofed weeks and denied sharing. |

## Current verification

| Check | Result | Scope |
|---|---|---|
| `flutter analyze --no-pub` | Passed, no issues | Full Flutter codebase after secure-session and account-isolation changes. |
| `flutter test --no-pub --reporter=compact` | Passed, 162 tests | Full mocked/unit/widget suite after Dad read-only shared health records UI. |
| `flutter test --no-pub --reporter=expanded test/auth_flow_test.dart` | Passed, 17 tests | Mocked auth, cross-repository session visibility, and local-first logout cleanup. |
| `flutter test --no-pub --reporter=compact test/auth_backend_integration_test.dart` | Passed, 15 tests | Auth REST/backend mock tests, including delayed account-switch token-refresh regression. |
| Backend `python -m pytest -q --tb=short` | Collection blocked by inherited `DEBUG` environment value being parsed as a boolean | The shell environment overrides `.env`; use a process-level boolean override. |
| Backend `$env:DEBUG='false'; python -m pytest -q --tb=short` | Passed, 113 tests | Automated backend suite, including Dad allowed/denied read, family ownership, attachment download, and Mom-only write enforcement. |
| `git diff --check` | Passed | No whitespace errors; Git emitted only existing LF/CRLF normalization warnings. |
| `flutter build apk --release --no-pub --quiet` | Passed | Updated source produced a 58.1 MB APK signed with the Android debug key and default emulator API URL. Not a distributable production release. |
| Android emulator install and launch | Passed | Latest APK with Dad sign-out changes installed on `emulator-5554`; `com.example.momcareai` process started and filtered runtime log showed no fatal exception. This verifies launch only, not authenticated behavior. |
| Live Mom A/B, attachment, vitals, Dad isolation | Passed (user-confirmed) | All four checks were exercised on the configured Android emulator with separate Mom A, Mom B, and Dad test sessions using synthetic data only. These were live manual checks, not automated end-to-end tests. |

## Phase-wise status

| Phase | Description | Status | Evidence and next work |
|---|---|---|---|
| Phase 8 | Gemini AI integration | ONGOING | Backend AI service, repository, endpoints, Mom/Dad Flutter clients, distinct system instructions, language handling, safety guardrails, history persistence, per-user throttling, and server-verified pregnancy context have automated coverage. Verify live Gemini configuration, deployment-wide rate limits, response safety, and conversation ownership against Firestore. |
| Phase 9A | Core user/family data integration | ONGOING | Authenticated clients and profile/family/pregnancy endpoints exist. Complete full ownership audit and live Mom/Dad linking checks. |
| Phase 10A Step 1 | Health records/vitals architecture audit | COMPLETED | Typed Flutter models, repository interfaces, and backend layers are present. |
| Phase 10A Step 2 | Backend schemas/repositories | COMPLETED | Health-record and vitals schemas/repositories exist; backend tests pass with a valid process-level `DEBUG` override. |
| Phase 10A Step 3 | Backend services/APIs | COMPLETED | Health-record, vitals, and sharing routes/services exist with automated API/ownership tests. Live service verification remains separate. |
| Phase 10A Step 4 | Supabase private attachment storage | ONGOING | Live synthetic upload/download passed. Complete production configuration review and lifecycle cleanup verification. |
| Phase 10A Step 5 | Flutter health records/vitals | COMPLETED | Automated/mock coverage passes and all four live checks passed with separate test accounts and synthetic data. |
| Phase 10A Step 6 | Dad health-record sharing | ONGOING | Read-only Dad UI is wired to family permission state; backend checks active family, Mom ownership, and `health_records` permission for list/detail/download; Dad responses omit Mom and family IDs. 113 backend and 162 Flutter tests pass. Live permission-enabled sharing remains unverified; no Mom sharing setting was changed during the isolation check. |

## Repository and environment findings

- Flutter SDK is available; Flutter 3.50.2 / Dart 3.14.2 was reported by the user and the local SDK builds successfully.
- An Android 17 emulator is available to Flutter. A Firebase Web API key is stored only in ignored `firebase.local.json`; separate Mom A, Mom B, and Dad test sessions were used for live checks.
- The repository `README.md` contained unresolved merge conflict markers; it has been replaced with local run/test instructions and links here.
- `.env` and the Firebase service-account file are ignored and are not listed as tracked files. Their contents were not printed or copied.
- `backend/.venv_broken` contained 4,227 tracked virtual-environment files. They were removed from Git’s index only; the local directory was left intact and added to `.gitignore`.
- Backend tests require `DEBUG` to be a boolean. An inherited shell `DEBUG` value overrides `.env` and currently causes validation errors; `README.md` sets a valid process-level value for local backend runs and tests.
- The current APK defaults to `http://10.0.2.2:8000/api/v1` and uses the debug signing configuration. Production API URL, release signing, privacy review, and deployment setup remain pending.
- Flutter token persistence now uses the secure-storage plugin for remembered sessions; the live checks used the secure-storage-backed emulator app and synthetic records only.

## Next actions

1. Verify Dad read-only sharing with an explicit Mom-approved test record and permission toggle; add a live pass before marking Step 6 complete.
2. Synthetic 71.3 kg vital was removed from active records after approval. Firestore had no exact `Synthetic attachment test` title match; the attachment record was left untouched rather than risk deleting another record.
3. Audit all other Mom/Dad feature persistence, ownership, account-bound caches, and offline/local-only stores; update this file after each milestone.
4. Complete Gemini, localization, data deletion, security, and deployment reviews; set up a production API URL and release signing only from owner-approved configuration.

## Constraints

- Keep Firebase on Spark and Supabase on Free; do not enable billing or migrate storage.
- Keep Gemini, Firebase Admin, and Supabase service-role credentials on the server and out of Git.
- Do not treat mocked tests, a successful build, or a prior upload test as current live verification.
- Do not proceed with Phase 10A Step 6 before the four live Step 5 checks pass.
