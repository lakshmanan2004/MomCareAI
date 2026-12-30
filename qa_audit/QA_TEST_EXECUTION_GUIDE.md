# MomCare AI — Test Execution Guide

All commands are reproducible from the repository root (`c:\Users\AD-LAB\Projects\MomCareAI`).

## 1. Existing Backend Test Suite (Mocked / Isolated)
> **Note:** Set `DEBUG=false` first to avoid `DEF-008` on Windows hosts where `DEBUG=WARN` is set in the OS environment.
```powershell
$env:DEBUG='false'
backend\.venv\Scripts\python.exe -m pytest backend\tests -v --tb=short
```

## 2. Independent Backend QA Audit Suite (Mocked / Isolated)
```powershell
$env:DEBUG='false'
$env:PYTHONPATH='backend'
backend\.venv\Scripts\python.exe -m pytest qa_audit\automated_tests\backend\test_independent_audit.py -v --tb=short
```

## 3. Flutter Static Analysis & Tests (Run in Your Local Terminal)
```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter test qa_audit\automated_tests\flutter\pregnancy_and_baby_audit_test.dart --no-pub
```

## 4. Android Debug APK Build Check
```powershell
flutter build apk --debug --no-pub
```

## 5. Optional Security & Coverage Scanners (Not Installed in Audit Sandbox)
```powershell
# In an isolated tooling venv (do not add to app requirements.txt):
pip install bandit pip-audit pytest-cov
bandit -r backend\app
pip-audit -r backend\requirements.txt
gitleaks detect --source .
$env:DEBUG='false'
backend\.venv\Scripts\python.exe -m pytest backend\tests --cov=backend/app --cov-report=term-missing
```

## 6. Approved Live Synthetic E2E (Requires Explicit Approval)
Only run against an isolated test Firebase/Supabase project with synthetic accounts:
```powershell
backend\.venv\Scripts\python.exe backend\tests\phase2_live.py --synthetic
```
*Always confirm cleanup of synthetic test accounts after execution.*

## 7. Evidence Artifacts
- [backend_existing_pytest.txt](evidence/backend_existing_pytest.txt) — 176 passed, 1 warning
- [backend_audit_pytest.txt](evidence/backend_audit_pytest.txt) — 56 passed
