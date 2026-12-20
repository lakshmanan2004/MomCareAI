from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.family_repository import FamilyRepository
from app.repositories.pregnancy_repository import PregnancyRepository
from app.repositories.sharing_repository import SharingRepository
from app.repositories.user_repository import UserRepository


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    return TestClient(app)


def _mock_user_auth(monkeypatch, uid: str, role: str, family_id: str = "fam-1"):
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
            "role": role,
            "family_id": family_id,
            "deletion_status": "active",
        },
    )


def _active_family():
    return {
        "family_id": "fam-1",
        "mom_uid": "mom-1",
        "dad_uid": "dad-1",
        "owner_uid": "mom-1",
        "mom_account_status": "active",
        "dad_account_status": "active",
        "status": "active",
    }


def _sample_profile(family_id: str = "fam-1"):
    return {
        "family_id": family_id,
        "last_menstrual_period": "2026-06-01",
        "baby_count": 1,
        "notes": "Feeling good",
        "created_at": "2026-06-01T00:00:00Z",
        "updated_at": "2026-06-01T00:00:00Z",
    }


def test_mom_can_access_pregnancy_profile_even_when_sharing_disabled(client, monkeypatch):
    _mock_user_auth(monkeypatch, uid="mom-1", role="mom")
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: _active_family())
    monkeypatch.setattr(
        SharingRepository,
        "get_permissions",
        lambda fid: {"family_id": fid, "pregnancy_profile": False},
    )
    monkeypatch.setattr(PregnancyRepository, "get_profile", _sample_profile)

    response = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 200
    assert response.json()["profile"]["family_id"] == "fam-1"


def test_dad_can_access_pregnancy_profile_when_permission_enabled(client, monkeypatch):
    _mock_user_auth(monkeypatch, uid="dad-1", role="dad")
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: _active_family())
    monkeypatch.setattr(
        SharingRepository,
        "get_permissions",
        lambda fid: {"family_id": fid, "pregnancy_profile": True},
    )
    monkeypatch.setattr(PregnancyRepository, "get_profile", _sample_profile)

    response = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response.status_code == 200
    assert response.json()["profile"]["family_id"] == "fam-1"


def test_dad_receives_403_when_permission_disabled_and_profile_not_fetched(client, monkeypatch):
    _mock_user_auth(monkeypatch, uid="dad-1", role="dad")
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: _active_family())
    monkeypatch.setattr(
        SharingRepository,
        "get_permissions",
        lambda fid: {"family_id": fid, "pregnancy_profile": False},
    )

    profile_fetched = False

    def fail_if_called(fid):
        nonlocal profile_fetched
        profile_fetched = True
        return _sample_profile(fid)

    monkeypatch.setattr(PregnancyRepository, "get_profile", fail_if_called)

    response = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response.status_code == 403
    assert profile_fetched is False


def test_dad_cannot_access_another_familys_pregnancy_profile(client, monkeypatch):
    _mock_user_auth(monkeypatch, uid="dad-other", role="dad", family_id="fam-other")
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: _active_family())
    monkeypatch.setattr(
        SharingRepository,
        "get_permissions",
        lambda fid: {"family_id": fid, "pregnancy_profile": True},
    )
    monkeypatch.setattr(PregnancyRepository, "get_profile", _sample_profile)

    response = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer other-dad-token"},
    )

    assert response.status_code == 403


def test_unauthenticated_request_is_rejected(client):
    response = client.get("/api/v1/families/fam-1/pregnancy")

    assert response.status_code == 401


def test_inactive_family_membership_is_rejected(client, monkeypatch):
    _mock_user_auth(monkeypatch, uid="dad-1", role="dad")
    inactive_family = {**_active_family(), "status": "archived"}
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: inactive_family)
    monkeypatch.setattr(
        SharingRepository,
        "get_permissions",
        lambda fid: {"family_id": fid, "pregnancy_profile": True},
    )
    monkeypatch.setattr(PregnancyRepository, "get_profile", _sample_profile)

    response = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response.status_code == 409

    # Also verify deactivated dad membership in an active family is rejected with 403
    deactivated_dad_family = {**_active_family(), "dad_account_status": "deleted"}
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: deactivated_dad_family)

    response_deactivated = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response_deactivated.status_code == 403


def test_missing_sharing_configuration_is_handled_securely(client, monkeypatch):
    _mock_user_auth(monkeypatch, uid="dad-1", role="dad")
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: _active_family())
    monkeypatch.setattr(SharingRepository, "get_permissions", lambda fid: None)
    monkeypatch.setattr(
        SharingRepository,
        "create_default_permissions",
        lambda fid: {"family_id": fid, "pregnancy_profile": False},
    )

    profile_fetched = False

    def fail_if_called(fid):
        nonlocal profile_fetched
        profile_fetched = True
        return _sample_profile(fid)

    monkeypatch.setattr(PregnancyRepository, "get_profile", fail_if_called)

    response = client.get(
        "/api/v1/families/fam-1/pregnancy",
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response.status_code == 403
    assert profile_fetched is False
