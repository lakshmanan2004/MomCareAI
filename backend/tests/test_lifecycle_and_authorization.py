from types import SimpleNamespace
from unittest.mock import patch

from fastapi import HTTPException
from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.family_repository import FamilyRepository
from app.repositories.pregnancy_repository import PregnancyRepository
from app.repositories.sharing_repository import SharingRepository
from app.repositories.user_repository import UserRepository
from app.services.pregnancy_service import PregnancyService
from app.services.sharing_service import SharingService
from app.services.user_service import UserService


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    return TestClient(app)


def test_mom_deletion_transfers_ownership_to_eligible_dad(monkeypatch):
    monkeypatch.setattr(UserRepository, "get_deletion_request", lambda uid: None)
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: (
            {"uid": "mom-1", "role": "mom", "family_id": "fam-1", "deletion_status": "active"}
            if uid == "mom-1"
            else {"uid": "dad-1", "role": "dad", "family_id": "fam-1", "deletion_status": "active"}
        ),
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda fid: {
            "family_id": "fam-1",
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "mom_account_status": "active",
            "dad_account_status": "active",
            "status": "active",
        },
    )
    monkeypatch.setattr(
        "app.services.user_service.auth.get_user",
        lambda uid: SimpleNamespace(uid=uid, disabled=False, email_verified=True),
    )

    transferred = {}
    deleted_users = []
    monkeypatch.setattr(UserRepository, "create_deletion_request", lambda uid: {"uid": uid})
    monkeypatch.setattr(UserRepository, "update_user", lambda uid, data: None)
    monkeypatch.setattr(UserRepository, "update_deletion_request", lambda uid, data: None)
    monkeypatch.setattr("app.services.user_service.auth.delete_user", lambda uid: None)
    monkeypatch.setattr(
        FamilyRepository,
        "transfer_ownership_to_dad",
        lambda **kwargs: transferred.update(kwargs) or {"owner_uid": kwargs["dad_uid"]},
    )
    monkeypatch.setattr(UserRepository, "delete_user", lambda uid: deleted_users.append(uid) or True)

    result = UserService.delete_account("mom-1")

    assert result["success"] is True
    assert result["status"] == "completed"
    assert transferred["family_id"] == "fam-1"
    assert transferred["mom_uid"] == "mom-1"
    assert transferred["dad_uid"] == "dad-1"
    assert deleted_users == ["mom-1"]


def test_mom_deletion_archives_without_transfer_when_dad_unverified(monkeypatch):
    monkeypatch.setattr(UserRepository, "get_deletion_request", lambda uid: None)
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: (
            {"uid": "mom-1", "role": "mom", "family_id": "fam-1", "deletion_status": "active"}
            if uid == "mom-1"
            else {"uid": "dad-1", "role": "dad", "family_id": "fam-1", "deletion_status": "active"}
        ),
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda fid: {
            "family_id": "fam-1",
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "mom_account_status": "active",
            "dad_account_status": "active",
            "status": "active",
        },
    )
    monkeypatch.setattr(
        "app.services.user_service.auth.get_user",
        lambda uid: SimpleNamespace(uid=uid, disabled=False, email_verified=False),
    )

    archived = {}
    monkeypatch.setattr(UserRepository, "create_deletion_request", lambda uid: {"uid": uid})
    monkeypatch.setattr(UserRepository, "update_user", lambda uid, data: None)
    monkeypatch.setattr(UserRepository, "update_deletion_request", lambda uid, data: None)
    monkeypatch.setattr("app.services.user_service.auth.delete_user", lambda uid: None)
    monkeypatch.setattr(
        FamilyRepository,
        "mark_mom_deleted_without_transfer",
        lambda **kwargs: archived.update(kwargs) or {"status": "archived"},
    )
    monkeypatch.setattr(UserRepository, "delete_user", lambda uid: True)

    result = UserService.delete_account("mom-1")

    assert result["success"] is True
    assert archived["family_id"] == "fam-1"
    assert archived["mom_uid"] == "mom-1"


def test_dad_deletion_deactivates_dad_and_preserves_mom_ownership(monkeypatch):
    monkeypatch.setattr(UserRepository, "get_deletion_request", lambda uid: None)
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {"uid": "dad-1", "role": "dad", "family_id": "fam-1", "deletion_status": "active"},
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda fid: {
            "family_id": "fam-1",
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "mom_account_status": "active",
            "dad_account_status": "active",
            "status": "active",
        },
    )

    deactivated = {}
    monkeypatch.setattr(UserRepository, "create_deletion_request", lambda uid: {"uid": uid})
    monkeypatch.setattr(UserRepository, "update_user", lambda uid, data: None)
    monkeypatch.setattr(UserRepository, "update_deletion_request", lambda uid, data: None)
    monkeypatch.setattr("app.services.user_service.auth.delete_user", lambda uid: None)
    monkeypatch.setattr(
        FamilyRepository,
        "deactivate_dad_membership",
        lambda **kwargs: deactivated.update(kwargs) or {"dad_account_status": "deleted"},
    )
    monkeypatch.setattr(UserRepository, "delete_user", lambda uid: True)

    result = UserService.delete_account("dad-1")

    assert result["success"] is True
    assert deactivated["family_id"] == "fam-1"
    assert deactivated["dad_uid"] == "dad-1"


def test_duplicate_deletion_request_is_idempotent(monkeypatch):
    monkeypatch.setattr(
        UserRepository,
        "get_deletion_request",
        lambda uid: {"uid": uid, "status": "completed", "auth_deleted": True, "cleanup_completed": True},
    )
    with patch("app.services.user_service.auth.delete_user") as mock_auth_delete:
        result = UserService.delete_account("mom-1")

    assert result["success"] is True
    assert result["status"] == "completed"
    mock_auth_delete.assert_not_called()


def test_failed_cleanup_recovery_skips_auth_delete(monkeypatch):
    monkeypatch.setattr(
        UserRepository,
        "get_deletion_request",
        lambda uid: {"uid": uid, "status": "cleanup_pending", "auth_deleted": True, "cleanup_completed": False},
    )
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {"uid": "dad-1", "role": "dad", "family_id": "fam-1", "deletion_status": "pending"},
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda fid: {
            "family_id": "fam-1",
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "mom_account_status": "active",
            "dad_account_status": "active",
            "status": "active",
        },
    )
    monkeypatch.setattr(UserRepository, "create_deletion_request", lambda uid: {"uid": uid})
    monkeypatch.setattr(UserRepository, "update_user", lambda uid, data: None)
    monkeypatch.setattr(FamilyRepository, "deactivate_dad_membership", lambda **kwargs: {"dad_account_status": "deleted"})
    monkeypatch.setattr(UserRepository, "delete_user", lambda uid: True)

    final_updates = []
    monkeypatch.setattr(UserRepository, "update_deletion_request", lambda uid, data: final_updates.append(data))

    with patch("app.services.user_service.auth.delete_user") as mock_auth_delete:
        result = UserService.delete_account("dad-1")

    mock_auth_delete.assert_not_called()
    assert result["success"] is True
    assert final_updates[-1]["status"] == "completed"
    assert final_updates[-1]["cleanup_completed"] is True


def test_dad_readonly_access_and_frozen_permissions_after_transfer(monkeypatch):
    transferred_family = {
        "family_id": "fam-1",
        "mom_uid": "mom-1",
        "dad_uid": "dad-1",
        "owner_uid": "dad-1",
        "mom_account_status": "deleted",
        "dad_account_status": "active",
        "status": "active",
    }
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: transferred_family)
    monkeypatch.setattr(
        PregnancyRepository,
        "get_profile",
        lambda fid: {"family_id": fid, "last_menstrual_period": "2026-06-01"},
    )

    # 1. Allowed to read when pregnancy_profile was already shared
    monkeypatch.setattr(
        SharingRepository,
        "get_permissions",
        lambda fid: {"pregnancy_profile": True, "health_records": False},
    )
    profile = PregnancyService.get_profile("fam-1", {"uid": "dad-1", "role": "dad"})
    assert profile["family_id"] == "fam-1"

    # 2. Denied when pregnancy_profile was NOT shared (or missing)
    monkeypatch.setattr(SharingRepository, "get_permissions", lambda fid: None)
    with pytest.raises(HTTPException) as exc:
        PregnancyService.get_profile("fam-1", {"uid": "dad-1", "role": "dad"})
    assert exc.value.status_code == 403

    # 3. Dad cannot update pregnancy profile even as owner_uid
    with pytest.raises(HTTPException) as exc_edit:
        PregnancyService.update_profile(
            "fam-1",
            {"uid": "dad-1", "role": "dad"},
            SimpleNamespace(model_dump=lambda **kw: {"notes": "edit"}),
        )
    assert exc_edit.value.status_code == 403

    # 4. Dad cannot change sharing permissions even as owner_uid
    with pytest.raises(HTTPException) as exc_share:
        SharingService.update_permissions(
            "fam-1",
            {"uid": "dad-1", "role": "dad"},
            SimpleNamespace(model_dump=lambda **kw: {"health_records": True}),
        )
    assert exc_share.value.status_code == 403


def test_deactivated_dad_cannot_access_family_or_pregnancy(monkeypatch):
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda fid: {
            "family_id": "fam-1",
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "mom_account_status": "active",
            "dad_account_status": "deleted",
            "status": "active",
        },
    )

    with pytest.raises(HTTPException) as exc:
        PregnancyService.get_profile("fam-1", {"uid": "dad-1", "role": "dad"})
    assert exc.value.status_code == 403


def test_create_profile_allows_new_user_without_existing_firestore_profile(client, monkeypatch):
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {"uid": "new-user-1", "email": "new@example.com", "email_verified": True},
    )
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: None)
    monkeypatch.setattr(
        UserRepository,
        "create_user",
        lambda uid, profile_data: {
            "uid": uid,
            **profile_data,
            "created_at": "2026-12-14T00:00:00Z",
            "updated_at": "2026-12-14T00:00:00Z",
        },
    )

    response = client.post(
        "/api/v1/users/profile",
        json={"display_name": "New Mom", "role": "mom"},
        headers={"Authorization": "Bearer new-user-token"},
    )

    assert response.status_code == 200
    assert response.json()["uid"] == "new-user-1"
