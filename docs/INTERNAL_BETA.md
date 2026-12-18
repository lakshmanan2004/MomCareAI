# MomCare AI internal beta checklist

This checklist is for isolated QA accounts only. Do not point a beta build at
production data until the privacy, clinical, and service-owner reviews are
complete.

## Build and configuration

1. Copy `backend/.env.example` to a private backend `.env` and provide Firebase,
   Supabase, email, and Gemini values through the deployment secret store. Never
   commit `.env`, service-account JSON, or API keys.
2. Keep Firebase on Spark and Supabase on Free. Do not enable billing as part of
   this checklist.
3. Use a unique release application ID and a real release keystore supplied by
   the release owner. The repository debug signing configuration is not a
   production release credential.
4. Build with `flutter build apk --release --build-name=1.0.0 --build-number=1`
   only after the release keystore and API endpoint have been approved.

## Required test session

- Create isolated Mom and Dad accounts and synthetic family data.
- Verify onboarding, date correction, sharing/revocation, records and private
  attachments, appointments/reminders, tasks, inbox state, AI history, wellness,
  delivery confirmation, postpartum transition, logout/account switching, and
  deletion retry.
- Test denied notification permission, offline/retry, background/resume,
  application restart, and revoked-family access.
- Record Firebase Auth, Firestore, Supabase, Gemini, and FCM evidence separately;
  mocked tests do not count as live-provider evidence.

## Rollback and recovery

- Stop distribution and preserve the build artifact and logs.
- Revert the beta API endpoint to the last approved backend version; do not run
  destructive migrations as a rollback shortcut.
- Revoke isolated test accounts and remove only their synthetic data after the
  test owner approves cleanup.
- For account deletion failures, use the authenticated retry flow and retain the
  deletion request for recovery rather than manually deleting shared records.

## Release gates

- Flutter analysis, full Flutter tests, backend tests, `git diff --check`, APK
  build, emulator smoke test, security review, privacy review, and clinical
  content review must be recorded in `PROJECT_STATUS.md`.
- Public release is blocked until real release signing, approved service
  configuration, live provider verification, notification delivery/deep links,
  accessibility/localization review, and clinical sign-off are complete.
