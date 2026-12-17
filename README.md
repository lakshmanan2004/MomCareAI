# MomCare AI

MomCare AI is an Android-first Flutter app with Mom and Dad portals. Its API is a FastAPI service backed by Firebase Authentication and Cloud Firestore. Health-record files use a private Supabase Storage bucket. Gemini requests are made by the backend.

The current implementation and verification status are tracked in [PROJECT_STATUS.md](PROJECT_STATUS.md). The app is still in development; a successful local build does not mean the live services or account-sharing flows have passed end-to-end verification.

## Run the Flutter app

Requirements: Flutter/Dart matching `pubspec.yaml`, Android Studio with an Android SDK, and an Android emulator or device.

```powershell
flutter pub get
flutter run -d emulator-5554 `
  --dart-define-from-file=firebase.local.json
```

Copy `firebase.local.json.example` to `firebase.local.json` and enter the Firebase Web API key from your Firebase project settings. The local file is ignored by Git. `API_BASE_URL` defaults to the Android emulator host `10.0.2.2` and local FastAPI port `8000`; change it there for another environment. Never put service-account or Gemini secrets in Flutter defines.

## Run the FastAPI backend

Create a Python virtual environment, install `backend/requirements.txt`, and copy `backend/.env.example` to `backend/.env`. Supply local Firebase Admin credentials and optional Gemini, email, and Supabase settings through that ignored `.env` file. Keep `DEBUG` set to `true` or `false`.

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
$env:DEBUG = 'false'
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Never commit `.env`, Firebase service-account files, Gemini keys, or Supabase service-role keys. Use only the free Firebase Spark and Supabase Free infrastructure unless billing is explicitly approved.

Remembered login sessions are stored through the platform secure-storage plugin (Android Keystore / iOS Keychain). Sessions with “Remember me” off remain in process memory and are not written to persistent storage.

## Verification

```powershell
# Flutter static analysis and tests
flutter analyze --no-pub
flutter test --no-pub

# Backend tests (from backend/)
$env:DEBUG = 'false'
python -m pytest -q
```

The account-switching security fix still needs live testing with separate Mom A and Mom B sessions. See the status document for test evidence, remaining gates, and deployment constraints.
