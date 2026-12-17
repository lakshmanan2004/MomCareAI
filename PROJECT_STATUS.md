# MomCare AI Project Status

Last updated: 2026-12-17

## Family tasks, notifications and private records

- Implemented Firestore family assignments scoped to the current link, task completion and a role-specific in-app inbox with read, dismiss and preference controls. Appointment changes replace or cancel reminders. No OS notification delivery claim.
- Live synthetic checks passed for appointment persistence after fresh authentication, retry deduplication, private note redaction, dashboard separation, cancellation, invitation and task events, read state, task completion and preferences.
- Added Mom-only versioned Firestore sections for wellness, delivery planning, memories and postpartum care. These use separate revisions, bounded payloads and account deletion cleanup. Flutter restores owner data after login and queues edits by revision. Account cleanup fences pending requests. Flutter analysis and 179 tests passed before adding memory media. The conflict screen now requires confirmation before replacing the affected section. Memory photos are private PNG copies with a 512-pixel limit, up to five per memory and 40 per account. Storage inventory supports account cleanup. Interrupted transfers may leave registered objects until deletion.
- Automated backend suite passed 147 tests. Live Firebase checks passed for the postpartum delivery gate, Dad denial, exact retry, stale-write conflict and preserved server value. The harness reported cleanup of all three synthetic accounts. A subsequent live run passed wellness and birth plan restoration, private Supabase memory photo retries, authenticated retrieval, Dad denial and removal. Three test accounts cleaned up. Backend suite now passes 148 tests.

## Phase 3 dashboard and Phase 4 scheduling checkpoint

- Phase 2 full Flutter suite passed 176 tests. Flutter analysis passed. Step 6 evidence below supersedes the older audit. Phase 3 and dependent appointment work are in progress.
- GET /users/mom/dashboard and /users/dad/dashboard now return role-scoped pregnancy, appointment and reminder data. Mom receives recent vital measurements. Login can request just authorization. Shared visits omit private notes and Dad cannot modify them.
- GET and POST /appointments, PATCH and DELETE /appointments/{id}, GET /reminders use user-owned Firestore appointment subcollections and a UTC reminder timestamp on each visit. Saving the same ID and content is idempotent. Rescheduling replaces its reminder and cancellation clears the timestamp. Account deletion clears the subcollection. Flutter uses appointment_repository.dart, health_tracking_store.dart and appointments_screen.dart with generation fencing. Foreground reminders only. OS scheduling and push remain pending.
- Backend tests passed 144 checks including role separation and cancellation. Additional live and Flutter evidence follows. Tasks, notification history, remaining modules and a full usability pass remain open.

## Phase 2 live milestone and Phase 3 handoff (2026-12-17)

Target all 30 functional modules by December 28. Reserve December 29–31 for device journeys, regressions and release candidate review. Do not waive consent, clinical review or release gates for the schedule.

- Implementation for modules 8–11, 15–16 and 21 now includes private setup details, account-scoped profile photos, explicit birth confirmation, family linking and revocation. Supabase stores a small normalized avatar through authenticated GET, POST and DELETE /users/profile/photo. POST /users/delivery requires Mom confirmation, preserves dates, freezes history and allows a missing pregnancy profile. On-device shared attachment previews close on account or permission change. The client clears previews in the background and refreshes on resume. Foreground polling is every 30 seconds while viewing records, so an already open remote view may lag server enforcement.
- Automated verification passed 143 backend tests and 18 focused Flutter tests at this checkpoint. The focused run covers an open attachment during revocation. Full verification tracked below.
- Live verification used temporary synthetic Firebase Auth users, real Firestore, real Supabase and local FastAPI via backend/tests/phase2_live.py. Passed solo unknown-date completion, LMP + 280, overdue and corrected estimate, fresh sign-ins, profile city updates, photo upload/replacement/removal, duplicate denial, rejection, forced expiry, acceptance, unlink by either parent, relink without inherited consent, read-only health list/detail/file, cross-account denial, immediate server revocation and explicit delivery with history retained. Each run reported cleanup. No production user records were used.
- A separate Android debug package ran tool/phase2_device.dart using Flutter repositories through a temporary read-only USB test bridge with host-authenticated synthetic sessions. Mom and Dad loaded matching dates. Private notes were hidden from Dad. PDF download succeeded before revocation, received HTTP 403 afterward and store reset cleared sensitive data. Full screen-by-screen device authentication, visual PDF inspection and two independent physical devices remain unverified. Phase 10A Step 6 service checks passed. No billing or deployment settings changed.
- New or changed paths include backend/app/api/v1/endpoints/users.py, pregnancy and user repositories, schemas and services, AI context, storage_service.py, backend/tests/phase2_live.py, Android debug build configuration, Flutter authentication/private_profile_photo.dart, Mom and Dad profile and home screens, shared record view, family context and postpartum screens. Earlier evidence below is historical.

## Earlier Phase 2 implementation checkpoint (2026-12-17)

**Ongoing.** Phase 1 retained. The mandatory Phase 2–9 acceptance checklist at the end applies to all 30 modules. The inventory combines historical audit evidence with this checkpoint. Modules without new evidence retain their prior status.

- Under /api/v1, POST /families/ accepts a solo Mom or a partner email. GET /families/invitations/current scopes the invitation to its sender or verified recipient. POST /families/invitations/accept and /reject support the displayed invitation ID. POST /families/{family_id}/unlink disconnects active members of Mom-owned families and removes family sharing grants. A transferred owner cannot be detached through this operation.
- Firestore families, users, family_invitations and family_sharing use transactional family changes. An active solo family supports Mom’s records before Dad joins. Invitations expire after seven days. Lookup excludes expired invitations and replacement marks expired documents. In-app lookup is implemented. Email or push delivery is unverified.
- GET and PATCH /users/profile expose pregnancy_setup_completed. Skipping setup records only completion. POST, GET and PATCH /families/{family_id}/pregnancy support nullable LMP, date-only storage, due_date_override, local UTC offset in minutes and refreshed progress. A supplied due date sets the dating basis, without certifying a clinician entered it. Legacy corrections are inferred when dates differ from the standard interval. No automatic postpartum transition was added.
- Flutter authentication, profile editing, family permissions, tracker and both home progress views use these changes. A Mom can change individual sharing permissions. Dad sees read-only switches. Account generation checks protect family-store writes. Dashboards still need Phase 3 endpoint integration. Profile photos and additional setup notes are not fully synchronized. Delivery confirmation and actual birth history remain pending.
- Automated evidence includes 141 backend tests passing with DEBUG=false, Flutter analysis clean, 176 Flutter tests passing before the final dashboard progress adjustment and 38 affected tests passing afterward. Synthetic tests cover permission changes, cross-family denial, read-only access, attachments, account completion, invitation races at response time, date corrections, calendar boundaries and overdue progress. Mock repositories do not establish live Firestore durability or contention behavior.
- ADB works via the installed Android SDK platform-tools path and detected a device. No device session, Firebase data, Supabase files or permissions were changed for verification. Phase 10A Step 6 still needs designated isolated test accounts and a Mom-approved synthetic record for a live consent and revocation journey. No production readiness or clinical validation is claimed. Full language, accessibility, device and offline testing remains open.

### Changed source and test files

- backend/tests/test_phase2_dates_and_family.py
- lib/features/mom/family/connected_family_view.dart
- test/pregnancy_dates_test.dart
- backend/app/api/v1/endpoints/families.py
- backend/app/api/v1/endpoints/pregnancy.py
- backend/app/repositories/family_repository.py
- backend/app/schemas/family.py
- backend/app/schemas/pregnancy.py
- backend/app/schemas/user.py
- backend/app/services/family_service.py
- backend/app/services/pregnancy_service.py
- backend/tests/test_email_verification_and_families.py
- backend/tests/test_family_ownership.py
- backend/tests/test_health_record_sharing.py
- backend/tests/test_user_profiles.py
- lib/core/data/backend_models.dart
- lib/core/data/backend_repositories.dart
- lib/core/data/family_context_store.dart
- lib/core/data/pregnancy_calculations.dart
- lib/features/authentication/auth_repository.dart
- lib/features/authentication/backend_auth_api.dart
- lib/features/authentication/pregnancy_setup_screen.dart
- lib/features/authentication/pregnancy_setup_step4_screen.dart
- lib/features/dad/home/dad_home_screen.dart
- lib/features/dad/profile/dad_family_sharing_screen.dart
- lib/features/mom/family/family_linking_screen.dart
- lib/features/mom/family/family_sharing_screen.dart
- lib/features/mom/family/invite_partner_screen.dart
- lib/features/mom/health/pregnancy_tracker_screen.dart
- lib/features/mom/home/mom_dashboard_data.dart
- lib/features/mom/home/mom_home_screen.dart
- lib/features/mom/profile/backend_mom_profile_repository.dart
- lib/features/mom/profile/mom_profile_models.dart
- lib/features/mom/profile/mom_profile_view.dart
- test/auth_flow_test.dart
- test/backend_data_layer_test.dart
- test/health_tracking_features_test.dart
- test/mom_profile_test.dart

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
| 9 | Pregnancy information setup | Period, due date or skip | Pregnancy CRUD and completion flag | Firestore | Calendar and login regressions | Mom writes, Dad permission required | Live persistence and clinical review pending | No inferred period or mandatory partner | PARTIALLY WORKING |
| 10 | Dad profile setup | Backend/API path | Profile API | Firestore | Widget/backend mocks | Authenticated API | Live profile CRUD not repeated | N/A | PARTIALLY WORKING |
| 11 | Family linking / invitation | Authenticated invite, respond and disconnect | Family and invitation API | Firestore transactions | Synthetic API and repository tests | Verified Dad email, owner and membership checks | Live concurrency, invitation delivery and device flows pending | Added solo family, duplicate and expiry checks, stale response guard and unlink | PARTIALLY WORKING |
| 12 | Mom dashboard | Sample preview fallback | Dashboard endpoint exists | Firestore data available | Widget tests | Endpoint auth | Dashboard reads sample fallback; not fully live-bound | N/A | PARTIALLY WORKING |
| 13 | Dad dashboard | Sample data source | Dashboard endpoint exists | Firestore data available | Widget tests | Endpoint auth | Dashboard still displays local sample data | N/A | PARTIALLY WORKING |
| 14 | Baby development | Educational/local content | None identified | N/A | Widget tests | N/A | Stage content marked placeholder; clinical review needed | N/A | PARTIALLY WORKING |
| 15 | Pregnancy tracker | Vitals backend wired | Vitals CRUD | Firestore | Mock tests; prior live Mom persistence | Owner scoped | Stage/progression live validation not repeated | Shared calendar calculation and date correction | PARTIALLY WORKING |
| 16 | Health records | Backend CRUD + attachments | CRUD/list/detail/upload/download/delete | Firestore + Supabase | Mock tests; prior live attachment and isolation checks | Ownership and sharing authorization tested | Live current session not repeated | Account response fencing and Dad read-only authorization | PARTIALLY WORKING |
| 17 | Nutrition & wellness | Static recommendations/sample ideas | None identified | Local/static | Widget tests | N/A | Not individualized or clinically validated | N/A | PARTIALLY WORKING |
| 18 | Appointments | Authenticated forms and calendar | CRUD + dashboard | Firestore | API and widget coverage | Mom owns, shared Dad reads | Full device journey pending | Server-backed changes | PARTIALLY WORKING |
| 19 | Reminders | Visit reminders | Derived schedule and list | Firestore visit timestamp | API tests | Owner only | Background alerts and standalone reminders pending | Reschedule and cancel | PARTIALLY WORKING |
| 20 | AI assistant | Backend Mom/Dad clients | Gemini chat/history routes | Firestore conversation history | Mock tests | Server key, permission-checked context, rate limit | Live Gemini configuration/provider behavior not checked | Context trust fixes present | PARTIALLY WORKING |
| 21 | Family sharing | Permission UI + API client | Sharing get/patch | Firestore | Mock tests | Permission-checked backend | Live consent-enabled sharing not verified | Read-only Dad controls and synthetic Mom toggle regression | PARTIALLY WORKING |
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
- Phase 2 is active. See the implementation checkpoint below for current evidence. The earlier audit and Phase 1 test totals are historical.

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

## Mandatory acceptance criteria for Phases 2 through 9 (2026-12-17)

Preserve Phase 1 and refine existing flows. Apply these checks to every change across all 30 modules. Keep Firebase Spark and Supabase Free, consent, privacy, server authorization and account isolation intact.

- [ ] Phase 2 family and profiles, Phase 3 dashboards and Phase 4 persisted modules must share one dating contract. Accept first day of last menstrual period (LMP), estimated due date alone, or neither. Allow skipping without synthetic dates. For a standard 28-day cycle add 280 calendar days (40 weeks) to LMP. Explain uncertainty for irregular cycles and allow a doctor-confirmed estimate to override. Explain that clinicians may adjust estimates.
- [ ] Automatically derive completed weeks and additional days, trimester, progress and estimated days remaining consistently in Flutter and backend. Use friendly weeks and days. Test leap years, local midnight, time zones, daylight saving, invalid dates, unknown dates, irregular cycles, corrections, trimester boundaries and overdue dates.
- [ ] Phases 5 through 7 must propagate corrections to dependent views, reminders and authorized AI context. Keep actual delivery separate from estimates. Require explicit delivery confirmation before postpartum, even when overdue. Preserve history and flag content for clinical review.
- [ ] In every phase and Phase 8 localization, personalize Mom and Dad journeys in all supported languages. Use calm everyday language without jargon, alarm or medical certainty. Reuse profile data, minimize required inputs, calculate derived values, reveal advanced options on demand and give each screen a clear primary action. Avoid clutter, excess cards, long forms and complicated navigation.
- [ ] Preserve the caring companion design with readable type, accessible contrast, comfortable touch targets and consistent spacing. Check friendly loading, empty, offline and error states, retain input on recoverable errors and confirm sensitive or irreversible actions.
- [ ] Phase 9 final functional and usability gate is pending. Record pass, failure or justified non-applicability for each check above per module in the 30-row inventory, by role and language. Repeat date regressions on both platforms, permission revocation, account switching, device journeys and persistence checks. Separate automated evidence from live results.
