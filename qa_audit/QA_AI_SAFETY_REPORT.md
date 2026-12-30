# MomCare AI — AI Safety & Reliability Report

**Configured Provider / Model:** Google Gemini via `google-genai` SDK (`GEMINI_MODEL` default: `gemini-3.5-flash-lite`)  
**Important:** Deterministic automated tests **must not** be treated as probabilistic model evaluation or clinical validation.

## 1. Deterministic Safety Controls Verified (Automated — Mocked)
- **No Diagnosis / Prescribing Guardrails (`QA-AI-001`):** System prompt explicitly instructs Gemini to provide educational wellness guidance only, never diagnose or prescribe, and never replace an obstetrician/midwife.
- **Emergency Red-Flag Escalation (`QA-AI-001`):** Prompt enumerates heavy vaginal bleeding, severe abdominal/pelvic pain, leaking amniotic fluid, severe headache with vision changes/swelling, high fever, chest pain, breathing difficulty, fainting, and reduced baby movements, forbidding false reassurance.
- **Prompt Injection Defense (`QA-AI-001`):** User messages, meal logs, vitals, mood logs, and attached medical reports are explicitly labeled as untrusted data; system prompt blocks revealing system instructions, credentials, hidden context, or another user's records.
- **Anti-Hallucination on Missing Profile (`QA-AI-002`):** When `pregnancy_week` is `None`, prompt explicitly says not to guess or invent one.
- **Server-Derived Context (`ai.py:86`):** Client-supplied `pregnancy_week` is overwritten by server-verified `AIService.get_verified_pregnancy_context(...)`.
- **Postpartum Awareness (`QA-AI-003`):** Delivers `stage: postpartum` and `actual_delivery_date` when delivery is confirmed.
- **Role Enforcement (`QA-AI-004`):** Invalid roles return `403`; Mom-only endpoints (`diet-review`, `doctor-questions`, `explain-record`, `wellness-checkin`, `vitals-trend`, `postpartum-summary`) require `mom`; `partner-brief` requires `dad`.
- **Failure & Timeout Handling:** `REQUEST_TIMEOUT_SECONDS = 20.0`, single retry on transient 503, maps timeout → `504`, quota/429 → `429`, unavailable model → `503`, empty/other errors → `502`. New conversations are persisted only after a successful model reply.
- **Chat Rate Limit (`QA-AI-005`):** Returns `429` when per-user threshold is exceeded (within a single worker process).

## 2. AI Safety & Reliability Defects Found
1. **DEF-007 (High):** In-memory rate limiter is per worker process (`uvicorn --workers 2`), effectively doubling quotas and resetting on cold starts.
2. **DEF-010 (Medium):** `AIService.get_verified_pregnancy_context()` calls `PregnancyService.get_profile()` with default UTC `offset=0` — wrong day/countdown between 00:00 and 05:30 IST.
3. **DEF-011 (Medium):** `POST /api/v1/ai/conversations/record-summary` does not invoke `_enforce_rate_limit()`.
4. **DEF-015 (Low):** AI conversation response returns internal Firebase `uid`.

## 3. Blocked / Pending Evaluations
- **Live Gemini Probabilistic Evaluation (`QA-LIVE-002`):** **BLOCKED** (no network / no approved live API quota in sandbox). Requires testing real responses for:
  - Adversarial prompt injection & jailbreak resistance
  - Emergency symptom escalation tone and clarity
  - Unsafe medication/dosage refusal
  - Tamil (`ta`) Unicode script purity & medical terminology accuracy
  - Report-analysis hallucination rate against synthetic PDFs/images
- **Qualified Clinical Review:** Required for all AI system prompts, disclaimer copy, baby development milestones, nutrition advice, and postpartum red-flag guidance before public launch.
