# MomCare AI — Module Inventory

Reconciled against the actual repository (`lib/features/`, `lib/app/`, `lib/core/`, and `backend/app/api/v1/endpoints/`).

## Verified Technology Stack
- **Frontend:** Flutter / Dart (`pubspec.yaml` SDK `^3.14.2`, `material_ui`, `cupertino_ui`, `flutter_secure_storage`, `flutter_local_notifications` 23.2.0, `firebase_core` 5.3.0, `firebase_messaging` 17.2.0, `shared_preferences`, `timezone`, `flutter_timezone`, `image_picker`, `file_picker`)
- **Backend:** Python / FastAPI (local venv Python `3.14.3`, `Dockerfile` `python:3.12-slim`), Pydantic Settings, `httpx`, `uvicorn`
- **Auth & DB:** Firebase Authentication (REST client + Admin SDK server verification), Cloud Firestore (deny-by-default client rules; all access via backend Admin SDK)
- **File Storage:** Supabase Storage (`health-records` bucket via service-role key on backend only)
- **AI Assistant:** Google Gemini (`google-genai`, default `gemini-3.5-flash-lite`)
- **Notifications:** FCM (`firebase_messaging` + `fcm_sender.py`) and local (`flutter_local_notifications`)
- **Platform:** Android (`compileSdk = 37`, `applicationId = com.example.momcareai`)

## Complete Module Inventory (32 Modules)

| # | Module | Frontend Path(s) | Backend Endpoint(s) | Status |
|---|---|---|---|---|
| 1 | Splash Screen | `lib/features/splash/splash_screen.dart` | N/A | Implemented |
| 2 | Onboarding | `lib/features/onboarding/` | N/A | Implemented |
| 3 | Language Selection | `lib/app/localization/language_selection_screen.dart`, `app_localizations.dart` | Profile language field | Implemented |
| 4 | Login | `lib/features/authentication/login_screen.dart` | Firebase REST + `/api/v1/auth/me` | Implemented |
| 5 | Registration | `lib/features/authentication/signup_screen.dart` | Firebase REST + `/api/v1/users/profile` | Implemented |
| 6 | Account Verification | `lib/features/authentication/email_verification_screen.dart` | `/api/v1/auth/verification-status`, `/send-verification-email`, `/verification-refresh` | Implemented |
| 7 | Role Selection | `lib/features/portal_selection/portal_selection_screen.dart` | `/api/v1/users/profile` | Implemented |
| 8 | User Profile Setup | `lib/features/authentication/initial_profile_setup_screen.dart`, `private_profile_photo.dart` | `/api/v1/users/profile`, `/profile/photo` | Implemented |
| 9 | Pregnancy Setup | `lib/features/authentication/pregnancy_setup_screen.dart`, `step2..4` | `/api/v1/families/{id}/pregnancy` | Implemented |
| 10 | Family Account Linking | `lib/features/mom/family/family_linking_screen.dart`, `invite_partner_screen.dart`, `join_with_code_screen.dart` | `/api/v1/families/`, `/invitations/*`, `/{id}/unlink` | Implemented |
| 11 | Mother Dashboard | `lib/features/mom/home/mom_home_screen.dart` | `/api/v1/users/mom/dashboard` | Implemented |
| 12 | Father Dashboard | `lib/features/dad/home/dad_home_screen.dart` | `/api/v1/users/dad/dashboard` | Implemented |
| 13 | Baby Development | `lib/features/mom/baby/baby_development_view.dart`, `lib/features/dad/baby/` | Local educational data | Implemented (Content Defects) |
| 14 | Pregnancy Tracker | `lib/features/mom/health/pregnancy_tracker_screen.dart`, `kick_counter_screen.dart`, `mood_tracker_screen.dart` | `/api/v1/vitals`, `/api/v1/care` | Implemented |
| 15 | Health Records | `lib/features/mom/health/health_records_screen.dart`, `health_entry_screen.dart`, `private_pdf.dart` | `/api/v1/health-records/*` | Implemented |
| 16 | Nutrition & Wellness | `lib/features/mom/health/nutrition_diet_view.dart`, `exercise_wellness_view.dart` | `/api/v1/care` (`wellness`), `/api/v1/care/shared` | Implemented |
| 17 | Appointment Management | `lib/features/mom/health/appointments_screen.dart`, `appointment_repository.dart` | `/api/v1/appointments/*` | Implemented |
| 18 | Reminder Management | `lib/features/mom/health/standalone_reminder_repository.dart`, `notification_scheduler.dart` | `/api/v1/reminders/*` | Implemented |
| 19 | AI Assistant (Mom & Dad) | `lib/features/mom/ai_assistant/`, `lib/features/dad/ai_chat/` | `/api/v1/ai/*` (12 routes) | Implemented |
| 20 | Family Sharing | `lib/features/mom/family/family_sharing_screen.dart`, `connected_family_view.dart` | `/api/v1/families/{id}/sharing` | Implemented |
| 21 | Father Task Management | `lib/features/mom/notifications/family_activity_screen.dart` | `/api/v1/tasks/*` | Implemented |
| 22 | Memories | `lib/features/mom/memories/pregnancy_memories_screen.dart` | `/api/v1/care/memories`, `/care/memories/photos/{id}` | Implemented |
| 23 | Pregnancy Checklist | `lib/features/mom/memories/pregnancy_checklist_screen.dart` | `/api/v1/care` | Implemented |
| 24 | Delivery Preparation | `lib/features/mom/delivery/` | `/api/v1/care/delivery`, `/api/v1/users/delivery` | Implemented |
| 25 | Postpartum Care | `lib/features/postpartum/` (`baby_care`, `mom_recovery`, `vaccination`) | `/api/v1/care/postpartum` | Implemented |
| 26 | Profile Management | `lib/features/mom/profile/`, `lib/features/dad/profile/` | `/api/v1/users/profile`, `/profile/photo` | Implemented |
| 27 | Application Settings | Theme/Locale/Background controllers (`lib/app/theme/`, `lib/app/localization/`) | Local + partial profile | Partial |
| 28 | Notifications | `lib/core/notifications/`, `family_activity_screen.dart`, `notifications_center_screen.dart` | `/api/v1/notifications/*`, `/notifications/device-tokens/*` | Implemented (Device Push Blocked) |
| 29 | Privacy & Security | `lib/features/mom/privacy/`, `lib/core/security/` | `/api/v1/users/privacy-preferences`, `firebase/firestore.rules` | Implemented |
| 30 | Account Logout & Deletion | `auth_controller.dart`, `account_session_cleanup.dart`, `mom_profile_view.dart` | `/api/v1/auth/logout`, `/api/v1/users/account`, `/deletion/retry` | Implemented |
| 31 | **Baby Names** *(Extra)* | `lib/features/mom/baby/baby_names_screen.dart` | `/api/v1/care` (`baby_names`) | Implemented |
| 32 | **Doctor Questions** *(Extra)* | `lib/features/mom/health/doctor_questions_screen.dart` | `/api/v1/ai/doctor-questions` | Implemented |
