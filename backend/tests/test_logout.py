from fastapi.testclient import TestClient
from firebase_admin import auth
from firebase_admin.exceptions import FirebaseError
import pytest

from app.main import app
from app.repositories.user_repository import UserRepository


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.services.auth_service.initialize_firebase", lambda: None)
    return TestClient(app)


def _mock_authenticated_user(monkeypatch, uid: str = "user-123", deletion_status: str = "active"):
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {
            "uid": uid,
            "email": f"{uid}@example.com",
            "email_verified": True,
        },
    )
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda requested_uid: {
            "uid": requested_uid,
            "role": "mom",
            "deletion_status": deletion_status,
        },
    )


def test_authenticated_logout_revokes_tokens_for_authenticated_uid(client, monkeypatch):
    _mock_authenticated_user(monkeypatch, uid="mom-1")
    revoked_uids = []
    monkeypatch.setattr(
        "app.services.auth_service.auth.revoke_refresh_tokens",
        lambda uid: revoked_uids.append(uid),
    )

    response = client.post(
        "/api/v1/auth/logout",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 200
    assert response.json() == {
        "success": True,
        "message": "Logged out successfully.",
        "uid": "mom-1",
    }
    assert revoked_uids == ["mom-1"]


def test_unauthenticated_logout_is_rejected(client):
    response = client.post("/api/v1/auth/logout")
    assert response.status_code == 401


def test_logout_with_invalid_token_is_rejected(client, monkeypatch):
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: (_ for _ in ()).throw(Exception("Invalid token")),
    )

    response = client.post(
        "/api/v1/auth/logout",
        headers={"Authorization": "Bearer bad-token"},
    )
    assert response.status_code == 401


def test_logout_preserves_account_deletion_policy(client, monkeypatch):
    _mock_authenticated_user(monkeypatch, uid="mom-pending", deletion_status="pending")
    revoked_uids = []
    monkeypatch.setattr(
        "app.services.auth_service.auth.revoke_refresh_tokens",
        lambda uid: revoked_uids.append(uid),
    )

    response = client.post(
        "/api/v1/auth/logout",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 403
    assert revoked_uids == []


def test_logout_ignores_arbitrary_uid_in_request_body(client, monkeypatch):
    _mock_authenticated_user(monkeypatch, uid="mom-1")
    revoked_uids = []
    monkeypatch.setattr(
        "app.services.auth_service.auth.revoke_refresh_tokens",
        lambda uid: revoked_uids.append(uid),
    )

    response = client.post(
        "/api/v1/auth/logout",
        json={"uid": "victim-uid"},
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 200
    assert response.json()["uid"] == "mom-1"
    assert revoked_uids == ["mom-1"]


def test_logout_handles_firebase_error_safely(client, monkeypatch):
    _mock_authenticated_user(monkeypatch, uid="mom-1")

    def raise_firebase_error(uid):
        raise FirebaseError(code="INTERNAL", message="secret-internal-credential-details")

    monkeypatch.setattr(
        "app.services.auth_service.auth.revoke_refresh_tokens",
        raise_firebase_error,
    )

    response = client.post(
        "/api/v1/auth/logout",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 502
    assert response.json()["detail"] == "Failed to revoke authentication session."
    assert "secret-internal-credential-details" not in response.text


def test_logout_handles_user_not_found_safely(client, monkeypatch):
    _mock_authenticated_user(monkeypatch, uid="mom-1")

    def raise_not_found(uid):
        raise auth.UserNotFoundError("secret-uid-lookup-detail")

    monkeypatch.setattr(
        "app.services.auth_service.auth.revoke_refresh_tokens",
        raise_not_found,
    )

    response = client.post(
        "/api/v1/auth/logout",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 404
    assert response.json()["detail"] == "Firebase user record not found."
    assert "secret-uid-lookup-detail" not in response.text


def test_existing_auth_me_endpoint_remains_intact(client, monkeypatch):
    _mock_authenticated_user(monkeypatch, uid="mom-1")

    response = client.get(
        "/api/v1/auth/me",
        headers={"Authorization": "Bearer valid-token"},
    )

    assert response.status_code == 200
    assert response.json()["success"] is True
    assert response.json()["user"]["uid"] == "mom-1"
