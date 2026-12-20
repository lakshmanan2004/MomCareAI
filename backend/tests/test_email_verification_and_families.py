from types import SimpleNamespace

from fastapi.testclient import TestClient
import pytest

from app.core.config import settings
from app.main import app
from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.services import auth_service as auth_service_module


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    monkeypatch.setattr(auth_service_module, "initialize_firebase", lambda: None)
    return TestClient(app)


def _mock_auth_context(
    monkeypatch,
    *,
    uid: str,
    email: str,
    role: str,
    token_verified: bool,
    admin_verified: bool,
    disabled: bool = False,
    family_id: str | None = None,
):
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {
            "uid": uid,
            "email": email,
            "email_verified": token_verified,
        },
    )
    monkeypatch.setattr(
        auth_service_module.auth,
        "get_user",
        lambda target_uid: SimpleNamespace(
            uid=target_uid,
            email=email,
            email_verified=admin_verified,
            disabled=disabled,
        ),
    )
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda target_uid: {
            "uid": target_uid,
            "email": email,
            "role": role,
            "family_id": family_id,
        },
    )


def test_unverified_dad_cannot_accept_invitation(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=False,
        admin_verified=False,
    )

    response = client.post(
        "/api/v1/families/invitations/accept",
        headers={"Authorization": "Bearer fake-token"},
    )

    assert response.status_code == 403
    assert response.json()["detail"] == "Please verify your email before accepting an invitation."


def test_verified_dad_can_accept_matching_invitation(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=True,
        admin_verified=True,
        family_id=None,
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_pending_invitation_by_email",
        lambda email: {
            "invitation_id": "inv-1",
            "family_id": "fam-1",
            "partner_email": "dad@example.com",
            "status": "pending",
        }
        if email.lower() == "dad@example.com"
        else None,
    )
    monkeypatch.setattr(
        FamilyRepository,
        "accept_invitation",
        lambda invitation_id, dad_uid, email: {
            "family_id": "fam-1",
            "dad_uid": dad_uid,
            "status": "active",
        },
    )

    response = client.post(
        "/api/v1/families/invitations/accept",
        headers={"Authorization": "Bearer fresh-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["success"] is True
    assert body["family"]["family_id"] == "fam-1"
    assert body["family"]["dad_uid"] == "dad-1"
    assert body["family"]["status"] == "active"


def test_verified_dad_can_reject_only_matching_pending_invitation(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=True,
        admin_verified=True,
    )
    rejected = []
    monkeypatch.setattr(
        FamilyRepository,
        "reject_pending_invitation",
        lambda email, dad_uid: rejected.append((email, dad_uid))
        or {"invitation_id": "invite-1", "status": "rejected"},
    )

    response = client.post(
        "/api/v1/families/invitations/reject",
        headers={"Authorization": "Bearer fresh-token"},
    )

    assert response.status_code == 200
    assert rejected == [("dad@example.com", "dad-1")]
    assert response.json()["invitation"]["status"] == "rejected"


def test_unrelated_dad_cannot_accept_another_persons_invitation(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-other",
        email="otherdad@example.com",
        role="dad",
        token_verified=True,
        admin_verified=True,
        family_id=None,
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_pending_invitation_by_email",
        lambda email: {
            "invitation_id": "inv-1",
            "family_id": "fam-1",
            "partner_email": "dad@example.com",
            "status": "pending",
        }
        if email.lower() == "dad@example.com"
        else None,
    )

    response = client.post(
        "/api/v1/families/invitations/accept",
        headers={"Authorization": "Bearer fresh-token"},
    )

    assert response.status_code == 404
    assert response.json()["detail"] == "No pending family invitation found."


def test_mom_cannot_accept_dad_invitation(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="mom-1",
        email="mom@example.com",
        role="mom",
        token_verified=True,
        admin_verified=True,
    )

    response = client.post(
        "/api/v1/families/invitations/accept",
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 403
    assert response.json()["detail"] == "You do not have permission to access this resource."


def test_dad_cannot_create_family_invitation(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=True,
        admin_verified=True,
    )

    response = client.post(
        "/api/v1/families/",
        json={"partner_email": "someone@example.com"},
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response.status_code == 403
    assert response.json()["detail"] == "You do not have permission to access this resource."


def test_already_linked_dad_cannot_join_another_family(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=True,
        admin_verified=True,
        family_id="existing-fam-1",
    )

    response = client.post(
        "/api/v1/families/invitations/accept",
        headers={"Authorization": "Bearer fresh-token"},
    )

    assert response.status_code == 409
    assert response.json()["detail"] == "You are already linked to a family."


def test_verification_status_uses_admin_sdk_as_authoritative_source(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=False,
        admin_verified=True,
    )

    response = client.get(
        "/api/v1/auth/verification-status",
        headers={"Authorization": "Bearer stale-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["uid"] == "dad-1"
    assert body["email"] == "dad@example.com"
    assert body["email_verified"] is True
    assert body["needs_token_refresh"] is True


def test_send_verification_email_returns_dev_link_only_in_development(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=False,
        admin_verified=False,
    )
    monkeypatch.setattr(
        auth_service_module.auth,
        "generate_email_verification_link",
        lambda email, action_code_settings=None: "https://momcareai-6b983.firebaseapp.com/__/auth/action?oobCode=test",
    )
    monkeypatch.setattr(settings, "APP_ENV", "development")
    monkeypatch.setattr(settings, "DEBUG", True)
    monkeypatch.setattr(settings, "BREVO_API_KEY", "")
    monkeypatch.setattr(settings, "SMTP_HOST", "")

    dev_response = client.post(
        "/api/v1/auth/send-verification-email",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert dev_response.status_code == 200
    dev_body = dev_response.json()
    assert dev_body["delivery_method"] == "dev_link"
    assert dev_body["verification_link"].startswith("https://momcareai-6b983.firebaseapp.com")

    monkeypatch.setattr(settings, "APP_ENV", "production")
    monkeypatch.setattr(settings, "DEBUG", False)

    prod_response = client.post(
        "/api/v1/auth/send-verification-email",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert prod_response.status_code == 503


def test_send_verification_email_uses_brevo_https_when_configured(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="mom-1",
        email="mom@example.com",
        role="mom",
        token_verified=False,
        admin_verified=False,
    )
    monkeypatch.setattr(
        auth_service_module.auth,
        "generate_email_verification_link",
        lambda email, action_code_settings=None: "https://momcareai-6b983.firebaseapp.com/__/auth/action?oobCode=test",
    )
    monkeypatch.setattr(settings, "BREVO_API_KEY", "test-brevo-key")
    monkeypatch.setattr(settings, "BREVO_SENDER_EMAIL", "sender@example.com")

    sent_payloads = []
    monkeypatch.setattr(
        auth_service_module.AuthService,
        "_send_brevo_email",
        lambda recipient, link: sent_payloads.append((recipient, link)),
    )

    response = client.post(
        "/api/v1/auth/send-verification-email",
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["delivery_method"] == "brevo"
    assert body["verification_link"] is None
    assert len(sent_payloads) == 1
    assert sent_payloads[0][0] == "mom@example.com"


def test_verification_refresh_detects_stale_vs_fresh_token(client, monkeypatch):
    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=False,
        admin_verified=True,
    )

    stale_resp = client.post(
        "/api/v1/auth/verification-refresh",
        headers={"Authorization": "Bearer stale-token"},
    )
    assert stale_resp.status_code == 200
    assert stale_resp.json()["email_verified"] is True
    assert stale_resp.json()["token_email_verified"] is False
    assert stale_resp.json()["token_refreshed"] is False

    _mock_auth_context(
        monkeypatch,
        uid="dad-1",
        email="dad@example.com",
        role="dad",
        token_verified=True,
        admin_verified=True,
    )

    fresh_resp = client.post(
        "/api/v1/auth/verification-refresh",
        headers={"Authorization": "Bearer fresh-token"},
    )
    assert fresh_resp.status_code == 200
    assert fresh_resp.json()["email_verified"] is True
    assert fresh_resp.json()["token_email_verified"] is True
    assert fresh_resp.json()["token_refreshed"] is True


def test_current_invitation_is_scoped_and_stale_actions_fail(client, monkeypatch):
    _mock_auth_context(monkeypatch, uid="d", email="dad@example.com", role="dad",
                       token_verified=True, admin_verified=True)
    def pending(email):
        assert email == "dad@example.com"
        return {"invitation_id": "new", "created_by_uid": "m", "family_id": "private"}
    monkeypatch.setattr(FamilyRepository, "get_pending_invitation_by_email", pending)
    headers = {"Authorization": "Bearer synthetic"}
    url = "/api/v1/families/invitations/"
    result = client.get(url + "current", headers=headers)
    assert result.status_code == 200
    assert result.json() == {"invitation_id": "new", "sender": None}
    for action in ("accept", "reject"):
        assert client.post(url + action + "?invitation_id=old", headers=headers).status_code == 404


def test_solo_family_does_not_invite(client, monkeypatch):
    _mock_auth_context(monkeypatch, uid="m", email="mom@example.com", role="mom",
                       token_verified=True, admin_verified=True)
    monkeypatch.setattr(FamilyRepository, "get_family_by_mom_uid", lambda uid: None)
    def solo(mom_uid, partner_email, existing_id):
        assert mom_uid == "m" and not partner_email and not existing_id
        return {"family_id": "solo", "status": "active"}
    monkeypatch.setattr(FamilyRepository, "create_family", solo)
    response = client.post("/api/v1/families/", json={}, headers={"Authorization": "Bearer synthetic"})
    assert response.status_code == 200
    assert "invitation" not in response.json()
