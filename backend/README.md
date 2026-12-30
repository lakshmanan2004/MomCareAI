# MomCare AI Backend — Setup & Deployment Guide

## Required Python Version
- **Python 3.14** (`.python-version`: `3.14.3`, `Dockerfile`: `python:3.14-slim`).
- Render deploys using `runtime: docker` (`render.yaml`, `rootDir: backend`), so the Docker image is the single source of truth for the production Python version. Do **not** add a conflicting `runtime.txt`.

## Production Dependency Installation
```powershell
python -m venv .venv
.venv\Scripts\python.exe -m pip install --no-cache-dir -r requirements.txt -c constraints.txt
```

## Development / Test Environment Setup
```powershell
python -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements-dev.txt -c constraints.txt
```

## Running Tests
> Set `DEBUG=false` on Windows hosts where `DEBUG=WARN` may exist in the OS environment (tracked separately in `DEF-008`).
```powershell
$env:DEBUG='false'
.venv\Scripts\python.exe -m pytest tests -v --tb=short
```

## Dependency Update Procedure
1. Create a fresh virtual environment using Python 3.14.
2. Update the target pin(s) in `requirements.txt` or `requirements-dev.txt`.
3. Install, run `pip check`, and regenerate `constraints.txt` (preserving `; sys_platform == "win32"` on `colorama`).
4. Run `pip-audit` in a separate tooling environment and review advisories.
5. Run the full `backend/tests` and `qa_audit/automated_tests/backend` suites before committing.

## Known Limitations
- `pip-audit` is not bundled in `requirements.txt` or `requirements-dev.txt`; run it in an isolated tooling venv or CI with network access.
- Do not commit `.env`, `secrets/`, or service-account JSON files.
