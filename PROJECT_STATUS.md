# MomCare AI Project Status

Last updated: 2026-12-27

## Family Tasks workflow & UI/UX checkpoint (2026-12-27)

- **Backend lifecycle & integrity** (`backend/app/services/family_tasks.py`, `backend/app/api/v1/endpoints/family_activity.py`, `backend/app/services/dashboard_service.py`, `backend/app/services/notifications.py`):
  - Added explicit `PENDING`, `COMPLETED`, `CANCELLED` lifecycle statuses while keeping full backward compatibility with legacy records and `once`/`daily` (`completed_dates`) tasks.
  - Added `family_id`, `created_by`, `assigned_to`, optional `notes` (`<= 500` chars), optional `due_date` (`YYYY-MM-DD`, validated server-side), `created_at`, `updated_at`, and `completed_at` fields.
  - Added `POST /tasks/{task_id}/cancel` for cancelling pending tasks (blocks completing cancelled tasks with `409`, blocks editing cancelled/completed one-time tasks with `409`).
  - Made completion idempotent (`emit_push=False` when already completed) so duplicate requests do not send duplicate notifications.
  - Updated push notification titles to privacy-safe copy (`You have a new family task.`, `A family task has been updated.`, `A family task has been cancelled.`, `Your partner completed a family task.`) and added `cancelled` handling in the in-app notification inbox.
- **Flutter Mom & Dad UI** (`lib/core/data/family_context_store.dart`, `lib/features/mom/notifications/family_activity_screen.dart`, `lib/features/mom/home/mom_home_screen.dart`, `lib/features/dad/home/dad_home_screen.dart`):
  - Mom screen: `Family Tasks` / `"Little things we do together."`, optional notes field, `One-time` / `Daily` selector, optional due date picker, 6 task suggestions, unlinked guidance with partner-link navigation, `Edit` & `Cancel` actions on pending tasks, and confirmed-save feedback (`"Task assigned successfully."`, `"Task updated successfully."`).
  - Dad screen: `My Family Tasks` / `"Be there for her, one little step at a time."`, read-only notes & due date, `"Assigned by Mom"`, `"Mark as completed"` action with `"Task completed. Your support makes a difference!"` feedback, and `"You're all caught up!"` empty state.
  - Dashboard cards on both Mom and Dad home screens now use `FamilyContextStore.activeTasks` and `isTaskCompletedForDay` so cancelled tasks are excluded and daily tasks reset by local day.
- **Automated verification:**
  - Backend full suite: **172 passed, 1 warning** (`fcm_sender.py` `Message.token` deprecation) in 5.16s, including `test_ft_lifecycle_validation_and_notifications` and `test_ft_assigned_and_finished_dates_rules` in `backend/tests/test_family_tasks_acceptance.py` plus `test_daily_task_resets_across_days_and_once_preserves_due_date` in `backend/tests/test_appointments_dashboard.py`.
  - **Assigned & Finished Date tracking (FT-36..FT-47):** Added auto server UTC `assigned_at` (never reset on edit), `completed_at` (null until completed, preserved on duplicate completion, clamped `>= assigned_at`, null when cancelled), client timestamp tampering rejected (`422` via `extra="forbid"`), and no timestamp fabrication for legacy records. Added Task Details bottom sheet in `FamilyActivityScreen` showing readable local dates (`27 Dec 2026`), `"No due date"`, `"Not completed yet"`, `"Cancelled"`, and `"Unavailable"` for missing legacy dates.
  - Flutter analysis/tests/APK build and physical-device visual/timezone/FCM/accessibility checks remain queued for the user's terminal. Not marked passed until executed.

## Current continuation verification (2026-12-18)

## Wellness food guidance improvement (2026-12-18)

- Authenticated wellness summaries now show broad educational food ideas (vegetables, beans/lentils, and fruit) with a clear care-team disclaimer instead of an empty card. No condition-specific or personalized medical claims were introduced.
- Verification: Flutter analysis clean; nutrition/health regression tests passed (10 tests); diff check passed.

## Pregnancy comparison consistency correction (2026-12-18)

- Live inspection found Week 12 displayed “lime” on the Mom dashboard but “plum” in Baby Development. The shared pregnancy comparison mapping now uses the Baby Development Week 12 reference (“plum”) in both places.
- Verification: Flutter analysis clean; pregnancy/dashboard/Baby Development tests passed (20 tests); diff check passed.

## Live Baby Development synchronization correction (2026-12-18)

- Live emulator inspection exposed a real defect: authenticated Mom dashboard showed Week 12, while `BabyDevelopmentView` defaulted to hardcoded Week 24.
- Fixed the Mom portal to pass the authenticated dashboard week into Baby Development and refresh the selected educational week when the live pregnancy context changes. Preview-only screens retain their explicit sample week.
- Flutter analysis passed; focused Baby Development/Mom dashboard/pregnancy tests passed (10 tests); debug APK built successfully. A fresh emulator install requires the local ignored Firebase dart-defines for login; no account data was changed during this check.

## Live emulator synchronization check (2026-12-18)

- The installed Mom app was launched on the Android emulator and its live dashboard displayed Week 12, 6 days and 190 days remaining.
- The authenticated Firestore record for the tested Mom account currently contains LMP 2026-09-19 and EDD 2027-06-26; backend pregnancy calculation independently returned Week 12, day 6, and 190 remaining days. The live dashboard and backend are synchronized for this record.
- Earlier observations of EDD 2027-06-16 were stale account data from before the current record update; no date was modified during this check.

## Pregnancy date selection clarity (2026-12-18)

- Pregnancy setup date cards now show the selected date directly inside the LMP or EDD card, reducing ambiguity about which date was picked. Existing validation and date-picker behavior are unchanged.
- Verification: Flutter analysis clean; pregnancy setup suite passed (6 tests); diff check passed.

## Pregnancy profile display correction (2026-12-18)

- Fixed `BackendMomProfileRepository.loadProfile()` so a transient dashboard refresh without a pregnancy payload falls back to the durable authenticated family pregnancy record. Persisted LMP values are no longer rendered as a misleading “Not set” state.
- The change does not fabricate or overwrite dates. Targeted profile/pregnancy regression tests passed (9 tests); Flutter analysis passed.

## Android Firebase and FCM configuration checkpoint (2026-12-18)

- `android/app/google-services.json` is present locally and its registered Android package matches the Flutter `applicationId` `com.example.momcareai`. The file contents and credentials are not included in this report.
- Kotlin DSL Gradle configuration now declares Google Services plugin `4.6.0` in `android/settings.gradle.kts` and applies `com.google.gms.google-services` in `android/app/build.gradle.kts`. Existing Flutter/Android build settings and Firebase SDK dependencies were preserved; no Analytics dependency was added.
- `**/google-services.json` is excluded by `.gitignore`; `git check-ignore` confirmed the app configuration is ignored. No production data or billing configuration was changed.
- Firebase initialization and authenticated FCM token lifecycle remain guarded in `FirebaseMessagingService`: initialization is attempted only with native configuration available, token registration/refresh uses the authenticated backend, and logout revokes the account's device tokens. Backend ownership and revoke tests are included in the full suite.
- Verification evidence: Flutter analysis PASS; Flutter suite PASS (179 tests); backend suite PASS (153 tests); `git diff --check` PASS; clean debug APK build PASS after clearing generated Gradle artifacts; emulator install/launch PASS with no fatal Android exception in the sampled log.
- Actual authenticated device-token generation and remote push delivery were not claimed from this non-interactive launch. They remain a device/live-provider verification item because token delivery requires an authenticated emulator session and an operational sender.
- Remaining Firebase Admin sender requirements: configure the backend's Firebase Admin service-account credentials and project ID through the existing secret/environment mechanism (never Flutter or source control), implement/enable the authorized event sender using registered token ownership and notification preferences, remove invalid tokens, and verify remote delivery/deep-link behavior on a signed-in test device. The local service-account file is not exposed or copied into the app.

## FCM authenticated-provider verification checkpoint (2026-12-18)

- An isolated synthetic Mom session registered exactly one Android token. The token's owner UID was confirmed to exist in Firebase Auth, and the token was unique to that account; token values and UIDs were not printed.
- One Firebase Admin SDK `dry_run=True` request passed. This verifies provider acceptance and effective sender permission, not device delivery.
- Added `backend/app/services/fcm_sender.py` and token-owner listing. The sender enforces account ownership, notification-category preferences, privacy-safe title/body limits, and invalid-token cleanup. Added focused ownership/preference regression tests.
- One controlled generic notification was sent only to the synthetic account's sole token: provider send returned `sent=1`. Android notification-service inspection did not show a posted notification because the app was foregrounded and the current client has no foreground-display handler. Actual OS receipt and tap routing therefore remain unverified; no real-user notification was sent.
- Verification after the sender change: backend suite 155 passed; Flutter suite 179 passed; Flutter analysis clean. The remaining device work is to add/verify foreground presentation (or background the app before a repeat explicitly authorized test), then verify notification tap routing.

## FCM foreground and navigation checkpoint (2026-12-18)

- Added `FirebaseMessaging.onMessage` handling with account-session cleanup, duplicate message-ID suppression, and integration with the existing `NotificationScheduler` channel. Foreground payloads are rendered only for an authenticated account, with non-sensitive title/body limits; logout clears listeners and deduplication state.
- Added terminated-launch handling through `getInitialMessage()` and retained background-tap routing. Navigation rechecks the current authenticated user and routes only to the role-appropriate home surface; no protected resource is opened directly from untrusted payload data.
- Backend sender/domain safeguards remain active: owner-scoped tokens, notification preferences, family authorization at event creation, and non-fatal delivery failures. Local scheduled reminders are not mirrored by this remote foreground path.
- Task assignment/completion and Mom appointment create/update paths now invoke the sender best-effort after persistence, with generic privacy-safe content and event IDs; sender failures are swallowed so committed domain operations remain successful. Invitation lifecycle and other family-event producers continue to use durable inbox state and remain candidates for additional event-specific push wiring.
- Automated/device evidence: Flutter analysis PASS; Flutter suite PASS (179); backend suite PASS (155); debug APK build PASS; emulator install/launch PASS with no fatal exception; `git diff --check` PASS.
- A second authorized generic message was sent while the synthetic app was backgrounded. Android `dumpsys notification` recorded an FCM notification for `com.example.momcareai` with private visibility, confirming actual OS receipt separately from provider acceptance. Foreground presentation is now implemented but still needs an interactive visual observation; notification-tap routing and terminated/cold-start tap behavior remain physical/manual checks.

## Phase 6 notification infrastructure checkpoint (2026-12-18)

- Stable package compatibility was checked against Flutter 3.50.2 / Dart 3.14.2. The selected local packages are `flutter_local_notifications` 23.2.0, `timezone` 0.11.2, and `firebase_messaging` 17.2.0. Android native Firebase configuration is now present and ignored by Git; REST Firebase Auth remains the existing authentication path.
- Local scheduling is implemented in `lib/core/notifications/notification_scheduler.dart`. Appointment and standalone reminder repositories now schedule account-scoped, stable device IDs, replace schedules on edits, and cancel them on completion/deletion. Generic notification text avoids pregnancy or medical details by default. Android permission declaration, API 35 notification permission handling, inexact-while-idle scheduling, and account-session cancellation are included.
- Restart recovery is covered by resynchronizing future appointment and reminder records whenever their authenticated repositories refresh. Durable Firestore/inbox state remains authoritative; denied local permission does not make a reminder appear successfully delivered.
- Android desugaring and compile SDK requirements for the selected plugin were added without enabling billing. No Firebase Admin credentials were added to Flutter and no production data was changed.
- Automated verification for this checkpoint: Flutter analysis clean; full Flutter suite target remains 179 tests (result recorded below after completion); backend suite remains 149 passed; `git diff --check` and debug APK build are required gates.
- Remote FCM, OS-level delivery inspection, notification-tap deep-link navigation, timezone-change/device-restart physical checks, and foreground/background/terminated delivery remain separately queued pending the backend sender and signed-in device run; no simulated push success is claimed. Medication, hydration, wellness, delivery, and postpartum schedules are only created when an explicit persisted reminder exists; no clinical schedule is fabricated.

### Phase 7 handoff

Phase 6 local implementation and automated verification gates are complete. Phase 7 (AI, pregnancy calculations, and wellness safety) is now queued without changing the established pregnancy calculation contract or making unverified clinical claims. The Phase 6 blocked live/device checks remain in the manual verification queue and must not be represented as delivery guarantees.

## Phase 7 AI, pregnancy and wellness checkpoint (2026-12-18)

- The existing Gemini backend integration was retained and hardened; no second AI service or client-side credential was introduced. Authenticated Mom/Dad requests continue through `/ai/chat`, server-derived pregnancy context, Firestore conversation history, role/owner checks, and per-user rate limiting.
- Verified context now includes pregnancy/postpartum stage, trimester, estimated due date, gestational/remaining days, and bounded baby count when those values are present in the authorized profile. Dad context still passes through the existing sharing-gated pregnancy service; unauthorized profiles produce no medical context.
- Medical safety instructions now explicitly reject diagnosis/prescribing, urgent-symptom false reassurance, prompt-injection attempts, system-prompt disclosure, credential disclosure, and cross-account data requests. Provider quota/rate exhaustion and unavailable-model errors map to safe user-facing HTTP responses without leaking upstream details.
- New conversations are persisted only after a successful Gemini response, preventing empty orphan conversations when the provider fails. Existing history remains owner- and portal-scoped.
- The Dad assistant no longer fills authenticated context with the unauthenticated sample due date. The Flutter Mom/Dad AI adapters remain backend-backed by default; mock services remain test-only.
- Authenticated wellness summaries no longer reuse the unauthenticated curated food/avoid-list sample. They now show the existing educational disclaimer until clinician-reviewed personalization exists; durable meals, hydration, exercise, mood and checklist records remain available through CareSync.
- Automated Phase 7 evidence: backend AI tests 23 passed; full backend suite 151 passed; focused Flutter AI/pregnancy suite 30 passed; analysis and diff checks remain required gates. Actual Gemini connectivity was not invoked because it would consume the configured external quota without explicit approval. This is recorded as live-provider BLOCKED, not simulated PASS.

## Phase 8 usability and integration checkpoint (2026-12-18)

- Mom Home quick-access actions for Baby Development and Nutrition now open their functional screens instead of the generic placeholder destination. Existing appointment, health, tracker, AI, memories, delivery and postpartum routes remain unchanged.
- Authenticated Dad shared-health views continue to render only permission-gated backend records; preview-only Mom/Dad data remains confined to unauthenticated preview paths. Authenticated wellness summaries no longer promote curated preview food/avoid lists.
- Full localization/accessibility/device review remains a verification activity, not something inferred from widget existence. Untranslated legacy strings, preview-only modules, OS notification deep links, and clinical content review remain explicitly tracked below.

### Current 30-module acceptance matrix

This matrix separates implementation, automated evidence, usability/localization review, and live/device evidence. `PARTIAL` means the code path exists but a release gate remains; it is not a live PASS.

| Module | Frontend / backend | Persistence | Automated | Usability / localization | Live / device | Remaining blocker |
|---|---|---|---|---|---|---|
| 1 Splash | COMPLETE / N/A | Local | PASS | Partial | Pending | Full lifecycle device pass |
| 2 Onboarding | COMPLETE / N/A | Local | PASS | Partial | Pending | Interrupted onboarding review |
| 3 Language | COMPLETE / N/A | Local | PASS | Partial | Pending | Full string audit |
| 4 Login | COMPLETE / Firebase REST | Firebase Auth | PASS | Partial | Partial | Production auth journey |
| 5 Sign up | COMPLETE / Firebase REST | Firebase Auth | PASS | Partial | Pending | Email delivery verification |
| 6 Verification | COMPLETE / Firebase REST | Firebase Auth | PASS | Partial | Pending | Expiry/device check |
| 7 Role | COMPLETE / profile API | Firestore | PASS | Partial | Pending | Live role onboarding |
| 8 Mom profile | COMPLETE / CRUD API | Firestore | PASS | Partial | Partial | Full live edit journey |
| 9 Pregnancy setup | COMPLETE / pregnancy API | Firestore | PASS | Partial | Partial | Clinical review/device journey |
| 10 Dad profile | COMPLETE / CRUD API | Firestore | PASS | Partial | Pending | Full live edit journey |
| 11 Family linking | COMPLETE / family API | Firestore transactions | PASS | Partial | Partial | Invitation delivery/live relink |
| 12 Mom dashboard | COMPLETE / dashboard API | Firestore + CareSync | PASS | Partial | Partial | Authenticated visual journey |
| 13 Dad dashboard | COMPLETE / dashboard API | Firestore | PASS | Partial | Partial | Authenticated visual journey |
| 14 Baby development | COMPLETE / educational local | N/A | PASS | Partial | Pending | Clinical content review |
| 15 Pregnancy tracker | COMPLETE / vitals API | Firestore | PASS | Partial | Partial | Clinical/device validation |
| 16 Health records | COMPLETE / CRUD + files | Firestore + Supabase | PASS | Partial | Partial | Full live attachment journey |
| 17 Nutrition & wellness | COMPLETE / CareSync | Firestore CareSync | PASS | Partial | Partial | Clinical personalization review |
| 18 Appointments | COMPLETE / CRUD API | Firestore | PASS | Partial | Partial | Device calendar/reminder check |
| 19 Reminders | COMPLETE / CRUD + local schedule | Firestore | PASS | Partial | Pending | Physical notification delivery |
| 20 AI assistant | COMPLETE / Gemini API | Firestore conversations | PASS | Partial | Partial | Live authenticated conversation persistence |
| 21 Family sharing | COMPLETE / sharing API | Firestore | PASS | Partial | Partial | Fresh live revocation journey |
| 22 Dad tasks | COMPLETE / family API | Firestore | PASS | Partial | Partial | Remote push remains blocked |
| 23 Memories | COMPLETE / CareSync + files | Firestore + Supabase | PASS | Partial | Partial | Multi-device visual check |
| 24 Delivery prep | COMPLETE / CareSync | Firestore | PASS | Partial | Partial | Clinical review |
| 25 Postpartum | COMPLETE / CareSync | Firestore | PASS | Partial | Partial | Clinical/device review |
| 26 Profile | COMPLETE / profile API | Firestore | PASS | Partial | Pending | Full live edit/delete |
| 27 Settings | Partial / mixed | Local + profile | PASS | Partial | Pending | Backend coverage for remaining settings |
| 28 Notifications | COMPLETE / inbox API + local + FCM client/sender | Firestore + device | PASS | Partial | Partial | Interactive foreground/background receipt and tap-routing evidence |
| 29 Privacy/security | COMPLETE / protected APIs | Firestore + owned cleanup | PASS | Partial | Partial | Live deletion verification |
| 30 Navigation/polish | Partial / router | Local session | PASS | Partial | Pending | Full route/back/deep-link audit |

### Phase 8 verification

| Check | Result |
|---|---|
| Flutter analysis | PASS: no issues found |
| Full Flutter suite | PASS: 179 tests |
| Focused navigation regression | PASS: 3 tests |
| Backend suite | PASS: 151 tests |
| Debug APK build | PASS |
| Emulator smoke test | PASS: installed/launched on `emulator-5554`; no fatal Android runtime exception in captured logcat |
| Git diff check | PASS: whitespace clean; line-ending normalization warning only |

Phase 8 implementation status is COMPLETE for safely implementable local changes. Phase 9 final testing/release preparation is opened. Live Gemini, FCM/deep-link delivery, full localization/accessibility, clinical review, account deletion, and cross-device family journeys remain verification blockers and are not marked PASS from automated tests alone.

## Phase 9 final testing and internal beta checkpoint (2026-12-18)

- Local notification taps now revalidate the active authenticated Mom account and route to the protected Mom home destination. Non-sensitive payloads are used; unauthenticated, Dad, revoked, or account-switched sessions do not navigate. Cold-start tap handling is wired through the existing navigator key. Remote FCM remains BLOCKED because this repository has no approved Firebase Flutter configuration or backend token-delivery service; no fake push path was added.
- Security/configuration inspection found no committed service-account keys or private credentials. `backend/.env.example` remains the configuration contract; real values were not printed or changed. Android release signing still uses the template debug signing config and therefore is not a production release artifact.
- Added `docs/INTERNAL_BETA.md` with isolated-account testing, configuration, release-gate, rollback, and recovery instructions. No deployment, billing, migration, or production-data operation was performed.
- Final automated evidence after Phase 9 changes: Flutter analysis clean; full Flutter suite 179 passed; backend suite 152 passed; debug APK build passed; emulator install/launch passed with no fatal Android runtime exception; navigation regressions passed; `git diff --check` passed.
- Internal beta readiness: BLOCKED pending approved live-provider verification and manual device sessions. Public production readiness: NOT READY. Outstanding severity remains high for live service/device evidence, medium for FCM/deep-link delivery, accessibility/localization and clinical review, and low for broader polish coverage.
- Approved live Gemini verification completed with synthetic prompts only: the configured `gemini-2.5-flash` model returned provider `404 NOT_FOUND` because it is no longer available to new users; the local development configuration and example were updated to `gemini-3.5-flash-lite`, after which a direct provider request returned `CONNECTED` and the existing `AIService._call_gemini` wrapper returned a non-empty response. No response, key, or synthetic user data was persisted. This consumes 3 approved requests and confirms provider connectivity/error handling; live authenticated conversation persistence remains a separate Firestore test.
- Added authenticated device-token lifecycle infrastructure: Firestore-backed token registration/revocation endpoints, UID ownership checks, logout cleanup, account-deletion cleanup, and a Flutter repository adapter. No token is generated or logged by the app until a platform FCM provider is configured. Backend token regression passes; this is infrastructure evidence, not proof of remote delivery.
- Exact FCM configuration still requiring approval: add the Firebase Flutter project configuration (`google-services.json` for Android and `GoogleService-Info.plist` for iOS), apply the Google Services Gradle/plugin setup, add approved `firebase_core`/`firebase_messaging` versions, and provide a server-side Firebase Admin credential or approved sender configuration for the backend. None of these files or credentials are present in this checkout, and no billing was enabled.
- Device-token registration now rejects reassignment of an existing token to another UID until the original account revokes it. Current regression evidence after this hardening: backend 153 passed; Flutter 179 passed; Flutter analysis clean; debug APK build and emulator launch remain passing. Live Firebase Auth/Firestore/Supabase account journeys were not run because the available harness performs destructive synthetic cleanup; separate approval is required before creating and deleting live test accounts.

### Consolidated remaining actions and approvals

1. Approve one isolated live-account lifecycle that includes cleanup/deletion, or provide pre-created disposable accounts, before running `backend/tests/phase2_live.py` for Auth, Firestore, Supabase, family, attachment, revocation, and AI conversation persistence evidence.
2. Approve Firebase native configuration changes: `google-services.json`, `GoogleService-Info.plist`, Google Services Gradle setup, and approved `firebase_core`/`firebase_messaging` versions.
3. Provide an approved server-side Firebase Admin sender configuration before testing remote FCM delivery. Do not place it in Flutter or source control.
4. Schedule manual device sessions for notification delivery, cold-start taps, timezone/restart behavior, accessibility, localization, and screen-reader review.
5. Obtain clinical review for educational baby-development, pregnancy, nutrition, postpartum, and urgent-symptom content before any public release.

### Authorized live synthetic verification (latest run)

- `backend/tests/phase2_live.py --synthetic` completed successfully with three newly-created `qa-<run>` accounts (Mom, Dad, outsider). Before cleanup, the harness asserted each UID prefix, family membership, attachment ownership path, and account-scoped record ownership. It then removed only those three accounts and their synthetic Firestore/Supabase records.
- Passed live Firebase Auth registration/sign-in/session restoration, profile persistence, solo pregnancy setup, overdue and corrected dates, invitation duplicate/reject/expiry/accept flows, synchronized family profiles, Firestore appointments/reminders/dashboards, task/inbox state, sharing permissions, Mom/Dad/outsider isolation, Supabase private PDF upload/download/retrieval/revocation, unlink/relink without inherited consent, delivery/postpartum gates, CareSync wellness restoration, private memory photo retrieval/removal, and profile avatar persistence/removal.
- No live AI request was made during this run; the approved Gemini quota was already consumed and no additional request was needed. Live authenticated AI conversation persistence remains queued separately.

### FCM implementation status

- Added official `firebase_core 5.3.0` and `firebase_messaging 17.2.0`, a guarded Flutter messaging lifecycle service, token refresh registration, logout revocation, secure role-checked routing, and backend Firestore token registration/revoke endpoints with ownership enforcement.
- Build and full Flutter tests pass without native Firebase config because the service fails closed when configuration is absent. Remote delivery is not claimed.
- Exact missing files/configuration: `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, Google Services Gradle plugin wiring, and the approved server-side FCM sender configuration. The repository has no Flutter Firebase config files; credentials must be supplied through the secure development configuration process and never committed.

- Fixed Android PDF rendering in `android/app/src/main/kotlin/com/example/momcareai/MainActivity.kt`: the protected temporary PDF is now fully written before `PdfRenderer` opens it, page bounds are validated, and the temporary file is always removed.
- Dad shared-record preview now has a Flutter channel regression that exercises a multi-page rendered result and verifies the `1 / 2` page control. The prior metadata-only behavior is no longer the expected result.
- `flutter build apk --debug --no-pub` passed. The APK installed successfully on `emulator-5554` and launched without a fatal application exception. This verifies package/build/launch; it is not a visual authenticated PDF inspection.
- The isolated QA variant (`MOMCARE_ISOLATED_QA=1`, package `com.example.momcareai.phase2qa`) also built, installed, and launched successfully on `emulator-5554` without a fatal exception.
- `flutter analyze --no-pub` passed with no issues. Full backend suite passed 148 tests with `DEBUG=false`. Full Flutter suite passed 179 tests after the dashboard ListTile assertion fix; the focused Dad sharing suite also passes.
- After wiring the authenticated wellness summary, the full Flutter suite was rerun: all 179 tests passed. Flutter analysis remained clean, the backend suite remained 148 passed, `git diff --check` passed, and a fresh debug APK build passed.
- After standalone reminder CRUD was added, Flutter analysis remained clean, the full Flutter suite passed all 179 tests, the backend suite passed 149 tests, and `git diff --check` passed.
- Final debug APK rebuild after standalone reminders and dashboard propagation passed successfully. No live account or production data was used.
- The standalone reminder UI edit/completion/delete regression passed in the appointment/reminder Flutter suite (5 tests); analysis remained clean and diff checks passed.
- The fresh debug APK was installed and launched on `emulator-5554`; logcat contained no fatal application exception. This is a package/runtime smoke check only, not authenticated visual evidence.
- After the final Mom/Dad refresh and Material-surface changes, the complete Flutter suite again passed all 179 tests, the backend suite passed all 148 tests, `flutter analyze --no-pub` remained clean, and `git diff --check` passed.
- A final debug APK rebuild after the dashboard changes passed successfully.
- The dashboard fix wraps interactive `ListTile` widgets in transparent `Material` ancestors, removing six framework assertion failures from the Mom pregnancy backend test.
- Authenticated Mom dashboard wellness summaries now read the account-scoped wellness and checklist stores after CareSync hydration, including today's water total, configured target, and daily-wellness completion state. Store listeners refresh the summary without reintroducing sample data; unauthenticated preview data remains explicitly marked as sample.
- Live wellness, delivery, private photo retrieval, denial, and synthetic deletion checks were user-confirmed and the test accounts were removed. No new live account or deletion operation was performed in this continuation.

## Phase 4 completion checkpoint (implementation and automated verification)

- Appointments remain authenticated Mom-owned CRUD records in Firestore, with sharing-gated read-only Dad views, UTC date/reminder handling, idempotent retries, cancellation/rescheduling behavior, dashboard refresh, and deletion cleanup.
- Standalone reminders are now implemented as Mom-owned Firestore `users/{uid}/reminders` records. `POST`, `GET`, `PATCH`, and `DELETE /reminders` enforce Mom authorization, validate bounded titles/notes and timezone-aware dates, preserve idempotent same-payload retries, reject conflicting duplicates, and are included with appointment reminders in the existing reminders response. Account deletion clears the reminder subcollection.
- Flutter now has `StandaloneReminderRepository` and an authenticated Personal reminders card in the Health > Reminders tab with create, complete/uncomplete, delete, loading, empty, retry, and save/update/delete error states. Unauthenticated preview screens do not call the backend.
- Dad tasks and in-app notifications remain backed by family-scoped Firestore state with role/link/privacy enforcement, read/dismiss/preferences controls, and account-scoped refresh. OS scheduling, push delivery and deep links remain intentionally deferred to Phase 6.
- Memories/checklist, delivery preparation, postpartum, and wellness/nutrition remain backed by versioned Mom-only CareSync sections with revision conflict handling, private photo storage where applicable, account-generation fencing, and deletion cleanup. Nutrition recommendations remain educational and require clinical validation before medical claims.
- Automated Phase 4 evidence after standalone reminder implementation: backend suite 149 passed; appointment/reminder and CareSync Flutter regressions passed; full Flutter analysis and suite rerun is tracked below. Live provider/device verification and clinical validation remain separate and pending.

## Phase 5 cross-module workflow start

- Dashboard responses now include Mom-owned standalone reminders alongside appointment reminders. `FamilyContextStore` keeps them account-scoped, clears them on reset/logout, and Mom Home exposes a compact Personal reminders entry that routes to Health > Reminders.
- Date corrections continue to use the shared pregnancy calculation contract in both dashboards; appointment and reminder timestamps remain server-owned UTC values. Family tasks and notification inbox state continue to refresh through the same authenticated dashboard load, preserving link and consent checks.
- This is implementation evidence only. Cross-device propagation, live unlink/relink revocation, and clinical review remain queued separately.
- Added a backend regression proving a standalone reminder survives the authenticated Mom dashboard projection; the complete backend suite remains green at 149 tests.
- Mom and Dad dashboard task cards now refresh the authenticated family store after returning from Family Activity, so Dad completion and Mom assignment counts/inbox state propagate without requiring an app restart. Authenticated notification header taps now open the durable Family Activity inbox; the local notification preview remains unauthenticated-only.

### Phase 5 implementation acceptance

- The ten required workflow families are covered by shared pregnancy calculations, authenticated dashboard projections, backend-owned appointments/reminders/tasks/notifications, CareSync persistence, sharing authorization, and account-generation cleanup. Automated coverage includes pregnancy/date regressions, health and attachment authorization, appointment/reminder CRUD, task/inbox state, CareSync revisions, family revocation, delivery/postpartum gates, and logout/account isolation.
- Implementation status: COMPLETE for safely implementable cross-module behavior. Automated verification: Flutter 179 passed, backend 149 passed, analysis clean, APK build passed. Live verification and clinical validation remain separately queued; no module is marked live PASS solely from mocks.
- Phase 6 has been opened for native notification scheduling/permissions and supported push/deep-link integration. The current app has no notification plugin or configured push provider; OS/background delivery therefore remains explicitly unimplemented rather than simulated.

## Phase 3 dashboard integration audit (authoritative continuation)

- Mom authenticated pregnancy cards derive week, additional days, trimester, progress and due date from `FamilyContextStore.pregnancyProfile` and the shared `PregnancyCalculations` contract. Dad uses the same calculation from the sharing-authorized pregnancy profile; no authenticated dashboard uses the local sample source.
- Mom authenticated summaries use backend dashboard vitals, Family Activity tasks/notifications, CareSync-backed wellness/checklist state, and the server-backed appointment repository. Dad shows only sharing-authorized pregnancy and next-appointment data plus current-family tasks. Private health notes and unrelated-family data are not placed in dashboard state.
- Refresh behavior is account-scoped and generation-fenced. Initial loads are deduplicated by `FamilyContextStore`; foreground resume and intentional return-to-Home refresh connected backend data. Appointment and wellness store listeners update dependent cards without a second dashboard fetch. Selecting the already-visible Home tab no longer forces an unnecessary request.
- Empty states are explicit for missing pregnancy setup, no linked family, disabled pregnancy sharing, no upcoming appointment, and no tasks/notifications. Loading and retry/error states are present for Mom and Dad backend loads. The unauthenticated preview remains clearly labeled and is never used for an authenticated session.
- Cards and quick actions route to functional Baby, Health Records, Nutrition, Appointments, Mood, Kick Counter, Family Activity, Mom Care, AI and Profile modules. The Dad task and appointment summaries now use transparent Material ancestors to keep interactive surfaces accessible and assertion-free.
- Automated Phase 3 evidence: Flutter analysis clean; focused dashboard/pregnancy tests passed; full Flutter suite 179 passed; backend suite 148 passed; APK build/install/launch smoke check passed. Live authenticated PDF visual inspection and a fresh Mom/Dad synchronization/unlink/relink journey remain queued because they require isolated manual accounts.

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
| 12 | Mom dashboard | Authenticated pregnancy, vitals, appointments, tasks, notifications and CareSync wellness summary; explicit unauthenticated preview | Dashboard endpoint + versioned care sections | Firestore data available | Backend/widget tests; live provider checks recorded above | Endpoint auth and account generation fencing | Push/background reminders and full authenticated visual journey remain unverified | Removed authenticated zero/empty wellness summary | PARTIALLY WORKING |
| 13 | Dad dashboard | Authenticated pregnancy, sharing-gated next appointment, tasks and family state; sample source only for unauthenticated preview | Dashboard endpoint | Firestore data available | Backend/widget tests; live family checks recorded above | Role and sharing authorization | Full authenticated PDF/dashboard visual journey remains manual | Removed authenticated sample dashboard path | PARTIALLY WORKING |
| 14 | Baby development | Educational/local content | None identified | N/A | Widget tests | N/A | Stage content marked placeholder; clinical review needed | N/A | PARTIALLY WORKING |
| 15 | Pregnancy tracker | Vitals backend wired | Vitals CRUD | Firestore | Mock tests; prior live Mom persistence | Owner scoped | Stage/progression live validation not repeated | Shared calendar calculation and date correction | PARTIALLY WORKING |
| 16 | Health records | Backend CRUD + attachments | CRUD/list/detail/upload/download/delete | Firestore + Supabase | Mock tests; prior live attachment and isolation checks | Ownership and sharing authorization tested | Live current session not repeated | Account response fencing and Dad read-only authorization | PARTIALLY WORKING |
| 17 | Nutrition & wellness | Static recommendations/sample ideas | None identified | Local/static | Widget tests | N/A | Not individualized or clinically validated | N/A | PARTIALLY WORKING |
| 18 | Appointments | Authenticated forms and calendar | CRUD + dashboard | Firestore | API and widget coverage | Mom owns, shared Dad reads | Full device journey pending | Server-backed changes | PARTIALLY WORKING |
| 19 | Reminders | Appointment and authenticated standalone reminder CRUD UI | Appointment-derived plus Mom-owned `/reminders` CRUD APIs | Firestore appointment timestamps and user reminder subcollection | Backend CRUD/authorization tests; Flutter reminder/appointment regressions | Mom ownership, bounded payloads, account cleanup | OS/background alerts and push remain Phase 6; live provider verification pending | Added standalone reminder persistence, retry-safe CRUD and cleanup | PARTIALLY WORKING |
| 20 | AI assistant | Backend Mom/Dad clients | Gemini chat/history routes | Firestore conversation history | Mock tests | Server key, permission-checked context, rate limit | Live Gemini configuration/provider behavior not checked | Context trust fixes present | PARTIALLY WORKING |
| 21 | Family sharing | Permission UI + API client | Sharing get/patch | Firestore | Mock tests | Permission-checked backend | Live consent-enabled sharing not verified | Read-only Dad controls and synthetic Mom toggle regression | PARTIALLY WORKING |
| 22 | Dad tasks | Authenticated task list/completion/inbox UI | Family-scoped task CRUD and completion endpoints | Firestore family task records | Backend and widget tests; live synthetic task events passed | Current-link and role authorization | OS push delivery remains unavailable; visual live journey pending | Added durable family task events and account-scoped refresh | PARTIALLY WORKING |
| 23 | Memories & checklist | Authenticated owner store with private photo retrieval | Versioned `/care/memories` persistence and photo endpoint | Firestore care section + private Supabase objects | Backend/Flutter tests; live photo retrieval, denial and deletion passed | Mom ownership and private object authorization | Multi-device visual inspection pending | Durable sync, conflict handling and cleanup | PARTIALLY WORKING |
| 24 | Delivery preparation | Authenticated owner store and delivery gate | Versioned `/care/delivery` persistence | Firestore care section | Backend/Flutter tests; live restoration passed | Mom-only ownership | Clinical validation and visual journey pending | Durable sync and revision conflict handling | PARTIALLY WORKING |
| 25 | Postpartum dashboard | Authenticated owner store and birth transition | Versioned `/care/postpartum` persistence | Firestore care section | Backend/Flutter tests; live birth-gate restoration passed | Mom-only ownership | Clinical validation and visual journey pending | Durable sync and cleanup | PARTIALLY WORKING |
| 26 | Profile | Profile API path | User CRUD | Firestore | Mock tests | Authenticated API | Full live edit/delete path not rechecked | Account cleanup | PARTIALLY WORKING |
| 27 | Settings | UI present | Partial logout API | Local preferences | Widget tests | Dad sign-out now ends session | Some settings remain local/simulated | Sign-out remediation present | PARTIALLY WORKING |
| 28 | Notifications | Authenticated in-app inbox/read/dismiss/preferences UI | Family-scoped notifications and preference endpoints | Firestore-derived inbox state | Backend/Flutter tests; live read/preferences checks passed | Role, family-link and privacy enforcement | OS push/background delivery and deep links remain pending | Durable in-app notification history and preference persistence | PARTIALLY WORKING |
| 29 | Privacy & security | Authenticated privacy preference loading/saving and real account controls | Authenticated preference, account deletion, and retry endpoints | Firestore user preferences; idempotent deletion request; owned data cleanup | Backend preference, family override, deletion retry and Flutter reauth/widget coverage | Family sharing override; ownership-scoped cleanup; stale preference response fencing | Live provider verification remains blocked; unsupported profile/notification consumers have no corresponding backend module yet | Replaced simulated sign-out/delete; recent-auth reauth and deletion retry; preference persistence and family-sharing enforcement | PARTIALLY WORKING |
| 30 | Polish/navigation | Router and tab navigation | N/A | Local onboarding state | Navigation/widget tests | Protected API paths covered in tests | Placeholder screens/routes remain; complete deep-link/device audit absent | N/A | PARTIALLY WORKING |

### Current-turn verification

| Check | Result |
|---|---|
| `flutter analyze --no-pub` | PASS: no issues found |
| `flutter test --no-pub --reporter=compact` | PASS: all 179 tests passed after the Android PDF preview and Mom dashboard assertion fixes |
| `flutter test --no-pub --reporter=compact test/privacy_and_security_test.dart` | PASS: all 4 privacy/security widget tests passed after Phase 1 account-control changes |
| Backend `python -m pytest -q --tb=short` with `DEBUG=false` | PASS: all 149 tests passed after standalone reminders and Phase 5 dashboard propagation |
| `git diff --check` | PASS: no whitespace errors; Git emitted only line-ending normalization warnings |
| Runtime/service checks | Fresh debug APK build passed after notification plugin/desugaring changes; authenticated live provider checks and actual notification delivery were not rerun in this continuation. Earlier synthetic Firebase/Firestore/Supabase checks are recorded separately above. |

### Aggregate and release assessment

- Modules audited: 30, by repository, endpoint, store, UI, and test inspection. No module earns PASS because the complete live workflow was not rerun.
- Issues identified: at least 12 confirmed integration gaps across the historical audit; the previously missing appointment, reminder, family-task, in-app notification, memories, delivery and postpartum persistence paths are now implemented and covered by the current 149-test backend suite plus Flutter regression coverage.
- Issues fixed in this continuation: Android PDF page rendering now writes the protected temp file before `PdfRenderer` opens it; Dad preview tests cover multi-page output; Mom dashboard ListTiles now have safe Material ancestors; authenticated Mom wellness summaries now reflect durable CareSync-backed water and checklist state. Existing Phase 2/3 remediation was retained.
- Open severity: High — authenticated visual PDF inspection and a fresh live Mom/Dad synchronization/unlink/relink journey still require manual isolated-account verification. Medium — OS push/background notification delivery, deep links, full offline recovery and clinical review remain incomplete. Low — placeholder educational/sample content and broader device/accessibility coverage.
- Missing integration/configuration: OS push/background notification scheduling and production provider validation remain pending. `.env` and Firebase local config files exist, but their values were deliberately not printed; secret validity and service connectivity remain unverified.
- Production readiness: NOT READY. Release signing/API environment, live service verification, privacy/account-deletion behavior, clinical validation, notification delivery, and the identified persistence gaps need resolution.
- Modified files in the current continuation: `android/app/src/main/kotlin/com/example/momcareai/MainActivity.kt` (safe multi-page PDF rendering), `test/dad_health_record_sharing_test.dart` (multi-page channel regression), `lib/features/mom/home/mom_home_screen.dart` (Material assertion fix, authenticated CareSync-backed wellness summary, and duplicate-refresh prevention), `lib/features/dad/home/dad_home_screen.dart` (safe authenticated Material surfaces and duplicate-refresh prevention), `lib/core/notifications/notification_scheduler.dart`, `lib/features/mom/health/appointment_repository.dart`, `lib/features/mom/health/standalone_reminder_repository.dart`, `pubspec.yaml`, `pubspec.lock`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, and this status report. Notification dependencies/configuration were added without migrations, credentials, billing, or production data changes.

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

## Pregnancy date validation remediation (2026-12-19)

Implementation is complete for the safely executable date-contract corrections. Flutter and backend now reject an expected due date that is equal to or earlier than the LMP, calculate the EDD from 280 calendar days, expose `days_past_due`, and keep overdue messaging distinct from estimated days remaining. The setup date pickers no longer arbitrarily prevent older valid dates (two-year LMP and one-year EDD windows); impossible/future dates continue to be rejected by validation. Mom dashboard due messaging consumes the shared calculation, and the existing Baby Development week synchronization remains intact.

Regression coverage added/updated:

- Flutter exact-date table covers 19 Sep 2026, 18 Dec 2026, 1 Jan 2027, 29 Feb 2028, and 31 Dec 2026, plus equal/earlier EDD rejection and overdue-day calculations.
- Backend covers the same calendar mappings, equal LMP/EDD rejection, and `days_past_due` response shape.
- Appointment calendar regression was made viewport-safe by ensuring the selected day is visible before tapping (the prior test was date/viewport flaky, not a production failure).

Verification for this milestone:

| Check | Result | Evidence |
|---|---|---|
| `flutter analyze --no-pub` | PASS | No issues found. |
| Full Flutter tests | PASS | 181 tests passed. |
| Backend tests | PASS | 161 passed with `$env:DEBUG='true'`; direct shell run without the override remains blocked by inherited `DEBUG=WARN`. |
| `git diff --check` | PASS | No whitespace errors. |
| Debug APK | PASS | `flutter build apk --debug --no-pub --dart-define-from-file=firebase.local.json`; APK produced successfully. |

Remaining acceptance items are intentionally separate from implementation: clinical review of educational pregnancy/wellness content, live provider/device verification where not already recorded, supported-language completeness, production API/release signing, and manual accessibility review. No production data, billing, credentials, or destructive live operations were used.

## Postpartum return-home fix (2026-12-19)

Returning from Postpartum previously left the authenticated Mom home with only an appointments link and a single postpartum button. This was caused by the dashboard intentionally replacing the pregnancy overview with a minimal `actualDeliveryDate != null` branch. The branch now renders a clear postpartum summary card with birth date, postpartum day count, and a functional Postpartum Care action. Pregnancy estimates remain hidden after confirmed delivery, while appointments and account-scoped records remain available. Flutter analysis and the Mom dashboard widget tests pass after this change; a debug APK was rebuilt successfully. Emulator installation was not uniquely targeted because multiple devices were connected, so physical visual confirmation remains queued.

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

### Synthetic postpartum reset (2026-12-19)

After user confirmation that the account was synthetic, a guarded Firebase Admin operation verified the requested email and Mom role, then removed only that account's `actual_delivery_date` and the matching family pregnancy-profile field. No unrelated account or record was modified. The emulator app was force-stopped and relaunched to reload pregnancy mode.

### Tamil Baby Development localization (2026-12-19)

The Baby Development screen had English literals in its authenticated Tamil view. Centralized Tamil/English strings now cover trimester labels, week controls, educational estimate, size/length/weight labels, topic titles and summaries, Mom body guidance, symptoms, loading/error/empty states, and bookmark tooltips. Flutter analysis passed and Baby Development plus pregnancy setup regressions passed (10 tests).

### Pregnancy profile feedback and persistence (2026-12-19)

The profile pregnancy editor now visibly warns about missing dates, future LMPs, due dates that are equal to/earlier than LMP, past/today due dates, and estimates at or beyond 41 weeks. Invalid combinations disable saving. Successful backend saves show confirmation; backend failures show a retryable error instead of silently closing. Existing profile loading already reads the durable family pregnancy record when the dashboard payload omits it, so onboarding LMP/EDD values are not replaced by placeholders. Mom profile, dashboard, and pregnancy regressions passed after the change.

The authenticated Mom dashboard backend load now has a 12-second timeout and transitions to its retry/error state instead of leaving the loading progress indicator indefinitely when the API or emulator network is unavailable.

The editor now preserves the onboarding/profile LMP and EDD exactly as entered when the LMP picker is changed; it does not silently replace the saved EDD. It shows a concise date-check result when the pair matches the 280-day estimate or when the entered pair differs, while only invalid test conditions block saving. The confirmation text is intentionally simple. Analysis and Mom profile tests pass.

Onboarding now shows the automatically calculated EDD immediately after an LMP is selected (`LMP + 280 calendar days`). The user can edit that EDD within the onboarding flow; an edited value is carried through the review step and persisted as the expected due date, while resetting returns to the calculated date. The review step displays both the entered LMP and the resulting EDD. Flutter analysis and the pregnancy setup suite (6 tests) pass.

Fixed an interaction defect where tapping the EDD card after entering an LMP switched to standalone-EDD mode and opened a stale/default date (the reported June 17 value). With an LMP selected, the EDD card now displays and edits the calculated/overridden EDD; standalone EDD mode is used only when no LMP was selected. For an LMP of 20 Oct 2026, the calculated EDD is 27 Jul 2027. Analysis and pregnancy setup tests remain passing.

The onboarding selected-date summary now displays pregnancy month, completed week, and additional days instead of only the raw calendar date. Updated widget expectations reflect the new user-facing result.

The LMP date picker now opens on the current month/day by default. The user can navigate backward or forward through the permitted date range and select the actual LMP; an existing selected LMP remains the initial date when editing. Analysis and pregnancy setup tests pass.

LMP/EDD linkage feedback now reports the exact signed day difference between an edited EDD and the LMP + 280-day estimate while preserving both entered dates. Profile date checks report the same earlier/later difference. This keeps clinician corrections possible without hiding the relationship between the two inputs.

When both LMP and an edited EDD are present but do not match the standard linked calculation, onboarding now hides the potentially misleading Month/Week/Days stage summary. It retains the entered dates and exact validation difference. EDD-only dating still shows its derived stage. Analysis and onboarding tests pass.

Removed the duplicate standalone EDD option card when LMP mode is active. The linked EDD is now shown once in the calculated EDD card with one Edit/Reset action; the standalone EDD card remains available only when the user chooses EDD without an LMP. Updated onboarding regression coverage passes.

Restored the alternate `Estimated Due Date (EDD)` option card at the user's request. It remains visible alongside the linked calculated EDD card; when LMP mode is active, tapping it edits the linked EDD rather than switching to an unrelated stale date. Standalone EDD selection remains available when no LMP is selected.

Clarification: the large linked EDD preview card was then removed as requested. The alternate `Estimated Due Date (EDD)` option card is the sole visible EDD card; in LMP mode it displays the calculated/edited date and opens the linked EDD editor. EDD-only mode continues to use the same card.

Unified baby-size labels across Mom Home and Baby Development. Week 8 now uses the same `strawberry` label in both surfaces (the previous dashboard `raspberry` label came from a separate table). Baby Development now has a gentle one-shot radar-ring pulse and week-scaled heart growth around the illustration; it does not run indefinitely, so widget tests settle normally. Analysis and Baby Development/date tests pass.

The Mom Home `Appointments` shortcut was previously rendered while the authenticated dashboard was still loading, which made the loading card appear appointment-specific. It now appears only after the dashboard reaches ready/empty state; loading and error states no longer show that shortcut. Analysis and Mom dashboard tests pass.

Authenticated Nutrition & Wellness now renders a non-empty generic “Avoid for now” food-safety list (alcohol; raw/undercooked animal foods; unpasteurised products; high-mercury fish; unsafe/unwashed food). It remains educational, not personalized medical advice, and retains the maternity-care-team disclaimer. The list is aligned with CDC/FDA food-safety guidance and Mom Health tests pass.

The user rejected static authenticated nutrition content. The authenticated backend summary has therefore been returned to an empty avoid list and the UI hides that section when no backend/AI guidance exists. The unauthenticated preview fixture remains unchanged for widget-preview tests; no authenticated food list is fabricated.
