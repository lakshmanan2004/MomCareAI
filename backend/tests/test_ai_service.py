from types import SimpleNamespace
from fastapi import HTTPException
import pytest

from app.core.config import settings
from app.repositories.ai_repository import AIRepository
from app.repositories.user_repository import UserRepository
from app.schemas.ai import AIChatRequest
from app.services.ai_service import AIService
from tests.test_ai_repository import _FakeFirestoreClient


@pytest.fixture
def fake_db(monkeypatch):
    db = _FakeFirestoreClient()
    monkeypatch.setattr("app.repositories.ai_repository.get_firestore_client", lambda: db)
    return db


def _mock_gemini_client(monkeypatch, generate_fn):
    monkeypatch.setattr(settings, "GEMINI_API_KEY", "test-secret-gemini-key")
    monkeypatch.setattr(settings, "GEMINI_MODEL", "gemini-2.5-flash")

    class _FakeModels:
        def generate_content(self, **kwargs):
            return generate_fn(**kwargs)

    class _FakeClient:
        def __init__(self, **kwargs):
            self.models = _FakeModels()

    monkeypatch.setattr("app.services.ai_service.genai.Client", _FakeClient)


def test_mom_and_dad_prompt_separation_and_safety_guardrails():
    mom_prompt = AIService.build_system_instruction(
        portal_role="mom",
        language="en",
        pregnancy_week=24,
    )
    dad_prompt = AIService.build_system_instruction(
        portal_role="dad",
        language="en",
        pregnancy_week=24,
    )

    assert "MomCare AI" in mom_prompt
    assert "DadCare AI" not in mom_prompt
    assert "DadCare AI" in dad_prompt
    assert "MomCare AI" not in dad_prompt

    for prompt in (mom_prompt, dad_prompt):
        assert "Never diagnose" in prompt
        assert "prescribe" in prompt
        assert "urgent warning signs" in prompt
        assert "false reassurance" in prompt
        assert "Week 24" in prompt


def test_tamil_and_english_responses_and_persistence(fake_db, monkeypatch):
    captured_configs = []

    def fake_generate(**kwargs):
        captured_configs.append(kwargs["config"])
        lang_text = kwargs["config"].system_instruction
        if "Tamil" in lang_text:
            return SimpleNamespace(text="போதுமான தண்ணீர் குடிக்கவும் மற்றும் ஓய்வெடுக்கவும்.")
        return SimpleNamespace(text="Stay hydrated and rest well.")

    _mock_gemini_client(monkeypatch, fake_generate)

    en_res = AIService.send_message(
        uid="mom-1",
        portal_role="mom",
        request=AIChatRequest(message="How can I stay hydrated?", language="en"),
    )
    assert en_res["assistant_message"]["content"] == "Stay hydrated and rest well."
    assert en_res["assistant_message"]["language"] == "en"

    ta_res = AIService.send_message(
        uid="dad-1",
        portal_role="dad",
        request=AIChatRequest(message="அம்மாவிற்கு எப்படி உதவலாம்?", language="ta"),
    )
    assert "தண்ணீர்" in ta_res["assistant_message"]["content"]
    assert ta_res["assistant_message"]["language"] == "ta"
    assert "Tamil" in captured_configs[1].system_instruction
    assert "DadCare AI" in captured_configs[1].system_instruction


def test_pregnancy_context_not_invented_when_missing(fake_db, monkeypatch):
    captured = {}

    def fake_generate(**kwargs):
        captured["system_instruction"] = kwargs["config"].system_instruction
        return SimpleNamespace(text="General prenatal guidance.")

    _mock_gemini_client(monkeypatch, fake_generate)

    AIService.send_message(
        uid="mom-1",
        portal_role="mom",
        request=AIChatRequest(message="What should I eat today?", language="en"),
    )

    assert "do not guess or invent" in captured["system_instruction"]

    AIService.send_message(
        uid="mom-1",
        portal_role="mom",
        request=AIChatRequest(
            message="What happens this week?",
            language="en",
            pregnancy_week=28,
        ),
        pregnancy_context={"trimester": "Third Trimester", "baby_count": 1},
    )

    assert "Week 28" in captured["system_instruction"]
    assert "Third Trimester" in captured["system_instruction"]
    assert "Baby count: 1" in captured["system_instruction"]


def test_verified_pregnancy_context_is_derived_from_profile_and_permission(monkeypatch):
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {"family_id": "family-1"},
    )
    monkeypatch.setattr(
        "app.services.ai_service.PregnancyService.get_profile",
        lambda family_id, user: {
            "pregnancy_progress": {"pregnancy_week": 24},
        },
    )

    week, context = AIService.get_verified_pregnancy_context("mom-1", "mom")
    assert week == 24
    assert context["stage"] == "pregnancy"
    assert context["trimester"] == "Second Trimester"

    def denied_profile(family_id, user):
        raise HTTPException(status_code=403, detail="sharing disabled")

    monkeypatch.setattr(
        "app.services.ai_service.PregnancyService.get_profile", denied_profile
    )
    assert AIService.get_verified_pregnancy_context("dad-1", "dad") == (None, None)


def test_cross_portal_conversation_rejected(fake_db, monkeypatch):
    _mock_gemini_client(
        monkeypatch,
        lambda **kwargs: SimpleNamespace(text="Reply"),
    )
    AIRepository.create_conversation(
        uid="user-1",
        portal_role="mom",
        conversation_id="conv-mom-only",
    )

    with pytest.raises(HTTPException) as exc:
        AIService.send_message(
            uid="user-1",
            portal_role="dad",
            request=AIChatRequest(
                conversation_id="conv-mom-only",
                message="Hello",
                language="en",
            ),
        )

    assert exc.value.status_code == 403


def test_gemini_missing_key_api_failure_and_timeout(fake_db, monkeypatch):
    monkeypatch.setattr(settings, "GEMINI_API_KEY", "")
    with pytest.raises(HTTPException) as exc_missing:
        AIService.send_message(
            uid="mom-1",
            portal_role="mom",
            request=AIChatRequest(message="Hello", language="en"),
        )
    assert exc_missing.value.status_code == 503

    # API error never exposes secret key or raw exception
    _mock_gemini_client(
        monkeypatch,
        lambda **kwargs: (_ for _ in ()).throw(
            RuntimeError("upstream failure with test-secret-gemini-key")
        ),
    )
    with pytest.raises(HTTPException) as exc_api:
        AIService.send_message(
            uid="mom-1",
            portal_role="mom",
            request=AIChatRequest(message="Hello", language="en"),
        )
    assert exc_api.value.status_code == 502
    assert "test-secret-gemini-key" not in exc_api.value.detail

    # Timeout maps cleanly to 504
    _mock_gemini_client(
        monkeypatch,
        lambda **kwargs: (_ for _ in ()).throw(TimeoutError("Request timed out")),
    )
    with pytest.raises(HTTPException) as exc_timeout:
        AIService.send_message(
            uid="mom-1",
            portal_role="mom",
            request=AIChatRequest(message="Hello", language="en"),
        )
    assert exc_timeout.value.status_code == 504


def test_empty_or_malformed_gemini_response_raises_502_without_persisting(fake_db, monkeypatch):
    _mock_gemini_client(monkeypatch, lambda **kwargs: SimpleNamespace(text="   "))

    conv = AIRepository.create_conversation(
        uid="mom-1",
        portal_role="mom",
        conversation_id="conv-empty",
    )
    assert conv["message_count"] == 0

    with pytest.raises(HTTPException) as exc:
        AIService.send_message(
            uid="mom-1",
            portal_role="mom",
            request=AIChatRequest(
                conversation_id="conv-empty",
                message="Hello",
                language="en",
            ),
        )
    assert exc.value.status_code == 502

    loaded = AIRepository.get_conversation(
        conversation_id="conv-empty",
        uid="mom-1",
        portal_role="mom",
    )
    assert loaded["total_messages"] == 0


def test_verified_context_includes_due_date_and_postpartum_stage(monkeypatch):
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {"family_id": "family-1"},
    )
    monkeypatch.setattr(
        "app.services.ai_service.PregnancyService.get_profile",
        lambda family_id, user: {
            "expected_due_date": "2027-01-20",
            "pregnancy_progress": {
                "pregnancy_week": 24,
                "remaining_days": 112,
                "gestational_days": 168,
            },
        },
    )
    week, context = AIService.get_verified_pregnancy_context("mom-1", "mom")
    assert week == 24
    assert context["estimated_due_date"] == "2027-01-20"
    assert context["remaining_days"] == 112
    assert context["stage"] == "pregnancy"

    monkeypatch.setattr(
        "app.services.ai_service.PregnancyService.get_profile",
        lambda family_id, user: {"actual_delivery_date": "2026-12-01"},
    )
    week, context = AIService.get_verified_pregnancy_context("mom-1", "mom")
    assert week is None
    assert context == {
        "stage": "postpartum",
        "actual_delivery_date": "2026-12-01",
    }


def test_provider_quota_is_mapped_without_leaking_provider_details(fake_db, monkeypatch):
    _mock_gemini_client(
        monkeypatch,
        lambda **kwargs: (_ for _ in ()).throw(
            RuntimeError("RESOURCE_EXHAUSTED quota for test-secret-gemini-key")
        ),
    )
    with pytest.raises(HTTPException) as exc:
        AIService.send_message(
            uid="mom-1",
            portal_role="mom",
            request=AIChatRequest(message="Hello", language="en"),
        )
    assert exc.value.status_code == 429
    assert "test-secret-gemini-key" not in exc.value.detail
