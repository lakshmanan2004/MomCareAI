from types import SimpleNamespace

from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.api.v1.endpoints import families
from app.services import family_service
from app.services.family_service import FamilyService


def _client() -> TestClient:
    app = FastAPI()
    app.include_router(families.router, prefix="/api/v1")
    return TestClient(app)


def test_claim_invitation_success_creates_verified_dad_and_links(monkeypatch):
    code = "482913"
    code_hash = FamilyService._hash_invite_code(code)
    created_users = []
    accepted = []

    monkeypatch.setattr(
        family_service.FamilyRepository,
        "get_pending_invitation_by_email",
        staticmethod(
            lambda email: {
                "invitation_id": "inv-1",
                "family_id": "fam-1",
                "partner_email": email,
                "invite_code_hash": code_hash,
                "code_attempts": 0,
            }
        ),
    )
    monkeypatch.setattr(family_service, "initialize_firebase", lambda: object())
    monkeypatch.setattr(
        family_service.firebase_auth,
        "create_user",
        lambda **kwargs: SimpleNamespace(uid="dad-new-1"),
    )
    monkeypatch.setattr(
        family_service.UserRepository,
        "create_user",
        staticmethod(lambda uid, data: created_users.append((uid, data))),
    )
    monkeypatch.setattr(
        family_service.FamilyRepository,
        "accept_invitation",
        staticmethod(
            lambda **kwargs: (accepted.append(kwargs) or {"family_id": "fam-1", "dad_uid": "dad-new-1"})
        ),
    )

    resp = _client().post(
        "/api/v1/families/invitations/claim",
        json={
            "email": "dad@example.com",
            "invite_code": code,
            "password": "StrongPassword123",
            "display_name": "Arun",
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["success"] is True
    assert body["uid"] == "dad-new-1"
    assert created_users[0][0] == "dad-new-1"
    assert created_users[0][1]["role"] == "dad"
    assert created_users[0][1]["email_verified"] is True
    assert accepted[0]["invitation_id"] == "inv-1"


def test_claim_invitation_wrong_code_increments_attempts(monkeypatch):
    bumped = []
    monkeypatch.setattr(
        family_service.FamilyRepository,
        "get_pending_invitation_by_email",
        staticmethod(
            lambda email: {
                "invitation_id": "inv-2",
                "family_id": "fam-2",
                "partner_email": email,
                "invite_code_hash": FamilyService._hash_invite_code("123456"),
                "code_attempts": 1,
            }
        ),
    )
    monkeypatch.setattr(
        family_service.FamilyRepository,
        "increment_code_attempts",
        staticmethod(lambda inv_id: (bumped.append(inv_id) or 2)),
    )

    resp = _client().post(
        "/api/v1/families/invitations/claim",
        json={
            "email": "dad@example.com",
            "invite_code": "999999",
            "password": "StrongPassword123",
        },
    )
    assert resp.status_code == 400
    assert bumped == ["inv-2"]


def test_claim_invitation_too_many_attempts_returns_429(monkeypatch):
    monkeypatch.setattr(
        family_service.FamilyRepository,
        "get_pending_invitation_by_email",
        staticmethod(
            lambda email: {
                "invitation_id": "inv-3",
                "family_id": "fam-3",
                "partner_email": email,
                "invite_code_hash": FamilyService._hash_invite_code("123456"),
                "code_attempts": 5,
            }
        ),
    )
    resp = _client().post(
        "/api/v1/families/invitations/claim",
        json={
            "email": "dad@example.com",
            "invite_code": "123456",
            "password": "StrongPassword123",
        },
    )
    assert resp.status_code == 429


def test_claim_invitation_missing_returns_uniform_400(monkeypatch):
    monkeypatch.setattr(
        family_service.FamilyRepository,
        "get_pending_invitation_by_email",
        staticmethod(lambda email: None),
    )
    resp = _client().post(
        "/api/v1/families/invitations/claim",
        json={
            "email": "unknown@example.com",
            "invite_code": "123456",
            "password": "StrongPassword123",
        },
    )
    assert resp.status_code == 400
    assert resp.json()["detail"] == FamilyService._GENERIC_CLAIM_ERROR
