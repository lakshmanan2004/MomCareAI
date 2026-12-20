from types import SimpleNamespace
from fastapi.testclient import TestClient
import pytest

from app.api.v1.endpoints.ai import reset_rate_limiter
from app.core.config import settings
from app.main import app
from app.repositories.user_repository import UserRepository
from app.services.ai_service import AIService
from tests.test_ai_repository import _FakeFirestoreClient


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    reset_rate_limiter()
    yield TestClient(app)
    reset_rate_limiter()


@pytest.fixture
def fake_db(monkeypatch):
    db = _FakeFirestoreClient()
    monkeypatch.setattr("app.repositories.ai_repository.get_firestore_client", lambda: db)
    return db


def _mock_users_and_tokens(monkeypatch, users_by_uid: dict[str, dict]):
    def verify_token(token: str, **_kwargs):
        # Token string matches uid for clean test routing
        if token not in users_by_uid:
            raise Exception("Invalid token")
        return {
            "uid": token,
            "email": f"{token}@example.com",
            "email_verified": True,
        }

    monkeypatch.setattr("app.core.security.auth.verify_id_token", verify_token)
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: users_by_uid.get(uid),
    )


def _mock_gemini(monkeypatch, generate_fn):
    monkeypatch.setattr(settings, "GEMINI_API_KEY", "test-secret-key")
    monkeypatch.setattr(settings, "GEMINI_MODEL", "gemini-2.5-flash")

    class _FakeModels:
        def generate_content(self, **kwargs):
            return generate_fn(**kwargs)

    class _FakeClient:
        def __init__(self, **kwargs):
            self.models = _FakeModels()

    monkeypatch.setattr("app.services.ai_service.genai.Client", _FakeClient)


def test_unauthorized_and_disallowed_role_requests(client, fake_db):
    assert client.post("/api/v1/ai/chat", json={"message": "Hello"}).status_code == 401
    assert client.get("/api/v1/ai/conversations").status_code == 401
    assert client.get("/api/v1/ai/conversations/conv-1").status_code == 401


def test_disallowed_role_and_pending_deletion_rejected(client, fake_db, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {
            "admin-1": {"uid": "admin-1", "role": "admin", "deletion_status": "active"},
            "deleted-mom": {"uid": "deleted-mom", "role": "mom", "deletion_status": "pending"},
        },
    )

    res_admin = client.post(
        "/api/v1/ai/chat",
        json={"message": "Hello"},
        headers={"Authorization": "Bearer admin-1"},
    )
    assert res_admin.status_code == 403

    res_deleted = client.post(
        "/api/v1/ai/chat",
        json={"message": "Hello"},
        headers={"Authorization": "Bearer deleted-mom"},
    )
    assert res_deleted.status_code == 403


def test_new_and_existing_conversations_and_history_retrieval(client, fake_db, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )
    _mock_gemini(
        monkeypatch,
        lambda **kwargs: SimpleNamespace(text="Drink water and rest well."),
    )

    # 1. Start new conversation
    first_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Tips for week 20?", "language": "en", "pregnancy_week": 20},
        headers={"Authorization": "Bearer mom-1"},
    )
    assert first_res.status_code == 200
    first_body = first_res.json()
    conv_id = first_body["conversation"]["conversation_id"]
    assert first_body["conversation"]["portal_role"] == "mom"
    assert first_body["conversation"]["uid"] == "mom-1"
    assert first_body["user_message"]["content"] == "Tips for week 20?"
    assert first_body["assistant_message"]["content"] == "Drink water and rest well."

    # 2. Continue existing conversation
    second_res = client.post(
        "/api/v1/ai/chat",
        json={"conversation_id": conv_id, "message": "What about iron?", "language": "en"},
        headers={"Authorization": "Bearer mom-1"},
    )
    assert second_res.status_code == 200
    assert second_res.json()["conversation"]["message_count"] == 4

    # 3. List conversations
    list_res = client.get(
        "/api/v1/ai/conversations",
        headers={"Authorization": "Bearer mom-1"},
    )
    assert list_res.status_code == 200
    assert len(list_res.json()["conversations"]) == 1
    assert list_res.json()["conversations"][0]["conversation_id"] == conv_id

    # 4. Get conversation history
    detail_res = client.get(
        f"/api/v1/ai/conversations/{conv_id}",
        headers={"Authorization": "Bearer mom-1"},
    )
    assert detail_res.status_code == 200
    detail_body = detail_res.json()
    assert detail_body["total_messages"] == 4
    assert len(detail_body["messages"]) == 4

    # 5. Missing conversation returns 404
    missing_res = client.get(
        "/api/v1/ai/conversations/non-existent",
        headers={"Authorization": "Bearer mom-1"},
    )
    assert missing_res.status_code == 404


def test_chat_uses_verified_server_pregnancy_context_not_client_week(
    client, fake_db, monkeypatch
):
    _mock_users_and_tokens(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )
    captured = {}

    def fake_generate(**kwargs):
        captured["instruction"] = kwargs["config"].system_instruction
        return SimpleNamespace(text="General guidance.")

    _mock_gemini(monkeypatch, fake_generate)
    monkeypatch.setattr(
        AIService,
        "get_verified_pregnancy_context",
        lambda uid, role: (9, {"trimester": "First Trimester"}),
    )

    response = client.post(
        "/api/v1/ai/chat",
        json={"message": "What changes now?", "pregnancy_week": 40},
        headers={"Authorization": "Bearer mom-1"},
    )

    assert response.status_code == 200
    assert "Week 9" in captured["instruction"]
    assert "Week 40" not in captured["instruction"]
    assert "First Trimester" in captured["instruction"]


def test_user_ownership_and_mom_dad_role_separation(client, fake_db, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {
            "mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"},
            "dad-1": {"uid": "dad-1", "role": "dad", "deletion_status": "active"},
            "mom-2": {"uid": "mom-2", "role": "mom", "deletion_status": "active"},
        },
    )
    _mock_gemini(monkeypatch, lambda **kwargs: SimpleNamespace(text="Guidance reply."))

    mom_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Mom question", "language": "en"},
        headers={"Authorization": "Bearer mom-1"},
    )
    mom_conv_id = mom_res.json()["conversation"]["conversation_id"]

    # Another user cannot read or append to mom-1's conversation
    assert (
        client.get(
            f"/api/v1/ai/conversations/{mom_conv_id}",
            headers={"Authorization": "Bearer mom-2"},
        ).status_code
        == 403
    )
    assert (
        client.post(
            "/api/v1/ai/chat",
            json={"conversation_id": mom_conv_id, "message": "Hijack"},
            headers={"Authorization": "Bearer mom-2"},
        ).status_code
        == 403
    )

    # Dad cannot access Mom's conversation and has separate Dad list
    assert (
        client.get(
            f"/api/v1/ai/conversations/{mom_conv_id}",
            headers={"Authorization": "Bearer dad-1"},
        ).status_code
        == 403
    )
    dad_list = client.get(
        "/api/v1/ai/conversations",
        headers={"Authorization": "Bearer dad-1"},
    )
    assert dad_list.status_code == 200
    assert dad_list.json()["conversations"] == []


def test_rate_limiting_per_user(client, fake_db, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {
            "mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"},
            "dad-1": {"uid": "dad-1", "role": "dad", "deletion_status": "active"},
        },
    )
    _mock_gemini(monkeypatch, lambda **kwargs: SimpleNamespace(text="Ok"))
    monkeypatch.setattr(settings, "AI_RATE_LIMIT_MAX_REQUESTS", 2)
    monkeypatch.setattr(settings, "AI_RATE_LIMIT_WINDOW_SECONDS", 60)

    for _ in range(2):
        res = client.post(
            "/api/v1/ai/chat",
            json={"message": "Hi"},
            headers={"Authorization": "Bearer mom-1"},
        )
        assert res.status_code == 200

    blocked = client.post(
        "/api/v1/ai/chat",
        json={"message": "One too many"},
        headers={"Authorization": "Bearer mom-1"},
    )
    assert blocked.status_code == 429

    # Independent per-user limit: dad-1 is still allowed
    dad_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Hi"},
        headers={"Authorization": "Bearer dad-1"},
    )
    assert dad_res.status_code == 200


@pytest.mark.parametrize(
    "payload",
    [
        {"message": "   "},
        {"message": "x" * 2001},
        {"message": "Hello", "language": "fr"},
        {"message": "Hello", "pregnancy_week": 46},
        {"message": "Hello", "uid": "spoofed"},
        {"message": "Hello", "portal_role": "dad"},
    ],
)
def test_invalid_requests_rejected_with_422(client, fake_db, monkeypatch, payload):
    _mock_users_and_tokens(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )

    res = client.post(
        "/api/v1/ai/chat",
        json=payload,
        headers={"Authorization": "Bearer mom-1"},
    )
    assert res.status_code == 422


def test_gemini_timeout_and_upstream_error_responses(client, fake_db, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )

    _mock_gemini(
        monkeypatch,
        lambda **kwargs: (_ for _ in ()).throw(TimeoutError("timed out")),
    )
    timeout_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Hello"},
        headers={"Authorization": "Bearer mom-1"},
    )
    assert timeout_res.status_code == 504

    _mock_gemini(
        monkeypatch,
        lambda **kwargs: (_ for _ in ()).throw(RuntimeError("test-secret-key leaked")),
    )
    error_res = client.post(
        "/api/v1/ai/chat",
        json={"message": "Hello"},
        headers={"Authorization": "Bearer mom-1"},
    )
    assert error_res.status_code == 502
    assert "test-secret-key" not in error_res.text


def test_existing_endpoints_remain_compatible(client, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )

    assert client.get("/health").status_code == 200
    me_res = client.get(
        "/api/v1/auth/me",
        headers={"Authorization": "Bearer mom-1"},
    )
    assert me_res.status_code == 200
    assert me_res.json()["user"]["uid"] == "mom-1"
