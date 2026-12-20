from fastapi.testclient import TestClient

from app.main import app
from app.repositories.device_token_repository import DeviceTokenRepository
from app.repositories.user_repository import UserRepository
from tests.test_ai_repository import _FakeFirestoreClient


def test_device_token_lifecycle_is_owned_and_revoked(monkeypatch):
    db = _FakeFirestoreClient()
    monkeypatch.setattr("app.repositories.device_token_repository.get_firestore_client", lambda: db)
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    users = {
        "mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"},
        "dad-1": {"uid": "dad-1", "role": "dad", "deletion_status": "active"},
    }
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {"uid": token, "email_verified": True},
    )
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: users.get(uid))
    client = TestClient(app)
    token = "synthetic-device-token-0123456789"
    headers = {"Authorization": "Bearer mom-1"}
    assert client.post(
        "/api/v1/notifications/device-tokens",
        headers=headers,
        json={"token": token, "platform": "android"},
    ).status_code == 200
    doc = db.collection(DeviceTokenRepository.COLLECTION).document(
        DeviceTokenRepository._id(token)
    ).get()
    assert doc.to_dict()["uid"] == "mom-1"
    assert client.post(
        "/api/v1/notifications/device-tokens/revoke",
        headers={"Authorization": "Bearer dad-1"},
        json={"token": token, "platform": "android"},
    ).status_code == 200
    assert db.collection(DeviceTokenRepository.COLLECTION).document(
        DeviceTokenRepository._id(token)
    ).get().exists
    assert client.post(
        "/api/v1/notifications/device-tokens/revoke",
        headers=headers,
        json={"token": token, "platform": "android"},
    ).status_code == 200
    assert not db.collection(DeviceTokenRepository.COLLECTION).document(
        DeviceTokenRepository._id(token)
    ).get().exists


def test_device_token_cannot_be_reassigned_between_accounts(monkeypatch):
    db = _FakeFirestoreClient()
    monkeypatch.setattr("app.repositories.device_token_repository.get_firestore_client", lambda: db)
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    users = {
        "mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"},
        "dad-1": {"uid": "dad-1", "role": "dad", "deletion_status": "active"},
    }
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {"uid": token, "email_verified": True},
    )
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: users.get(uid))
    client = TestClient(app)
    payload = {"token": "synthetic-device-token-987654321", "platform": "android"}
    assert client.post(
        "/api/v1/notifications/device-tokens",
        headers={"Authorization": "Bearer mom-1"},
        json=payload,
    ).status_code == 200
    assert client.post(
        "/api/v1/notifications/device-tokens",
        headers={"Authorization": "Bearer dad-1"},
        json=payload,
    ).status_code == 409
