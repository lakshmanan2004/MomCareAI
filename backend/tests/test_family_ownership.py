from datetime import datetime, timedelta, timezone

from unittest.mock import MagicMock, patch

from app.repositories.family_repository import FamilyRepository


@patch("app.repositories.family_repository.firestore.transactional", new=lambda fn: fn)
@patch("app.repositories.family_repository.get_firestore_client")
def test_create_family_initializes_ownership_fields(mock_firestore):
    db = MagicMock()
    mock_firestore.return_value = db

    family_ref = MagicMock()
    family_ref.id = "test-family-id"

    invitation_ref = MagicMock()
    invitation_ref.id = "test-invitation-id"

    mom_ref = MagicMock()
    mom_ref.get.return_value.to_dict.return_value = {"role": "mom"}
    db.collection.return_value.document.side_effect = [family_ref, invitation_ref, mom_ref]
    result = FamilyRepository.create_family(
        mom_uid="test-mom-uid",
        partner_email="dad@example.com",
    )

    family_data = db.transaction.return_value.create.call_args_list[1].args[1]

    assert family_data["mom_uid"] == "test-mom-uid"
    assert family_data["dad_uid"] is None
    assert family_data["owner_uid"] == "test-mom-uid"
    assert family_data["mom_account_status"] == "active"
    assert family_data["dad_account_status"] == "not_linked"
    assert family_data["ownership_transferred_at"] is None

    assert result["owner_uid"] == "test-mom-uid"
    assert result["mom_account_status"] == "active"
    assert result["dad_account_status"] == "not_linked"


@patch("app.repositories.family_repository.firestore.transactional", new=lambda fn: fn)
@patch("app.repositories.family_repository.get_firestore_client")
def test_accept_invitation_initializes_dad_ownership_status(
    mock_firestore,
):
    db = MagicMock()
    mock_firestore.return_value = db

    invitation_doc = MagicMock()
    invitation_doc.exists = True
    invitation_doc.to_dict.return_value = {
        "partner_email": "dad@example.com",
        "created_by_uid": "test-mom-uid",
        "expires_at": datetime.now(timezone.utc) + timedelta(days=1),
        "family_id": "test-family-id",
        "status": "pending",
    }

    family_doc = MagicMock()
    family_doc.exists = True
    family_doc.to_dict.return_value = {
        "mom_uid": "test-mom-uid",
        "dad_uid": None,
        "status": "pending",
    }

    invitation_ref = MagicMock()
    invitation_ref.get.return_value = invitation_doc

    family_ref = MagicMock()
    family_ref.get.return_value = family_doc
    dad_ref = MagicMock()
    dad_ref.get.return_value.to_dict.return_value = {"role": "dad"}

    db.collection.return_value.document.side_effect = [
        invitation_ref,
        family_ref,
        dad_ref,
        MagicMock(),
    ]

    result = FamilyRepository.accept_invitation(
        invitation_id="test-invitation-id", email="dad@example.com",
        dad_uid="test-dad-uid",
    )

    family_update = db.transaction.return_value.update.call_args_list[0].args[1]

    assert family_update["mom_uid"] == "test-mom-uid" if "mom_uid" in family_update else True
    assert family_update["dad_uid"] == "test-dad-uid"
    assert family_update["owner_uid"] == "test-mom-uid"
    assert family_update["mom_account_status"] == "active"
    assert family_update["dad_account_status"] == "active"
    assert family_update["ownership_transferred_at"] is None

    assert result["owner_uid"] == "test-mom-uid"
    assert result["dad_account_status"] == "active"


@patch("app.repositories.family_repository.get_firestore_client")
def test_ownership_migration_preview_detects_missing_fields(
    mock_firestore,
):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "old-family"
    document.to_dict.return_value = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "status": "active",
    }

    db.collection.return_value.stream.return_value = [document]

    result = FamilyRepository.preview_ownership_migration()

    assert len(result) == 1
    assert result[0]["status"] == "needs_migration"

    updates = result[0]["proposed_updates"]

    assert updates["owner_uid"] == "mom-123"
    assert updates["mom_account_status"] == "active"
    assert updates["dad_account_status"] == "active"
    assert updates["ownership_transferred_at"] is None

    db.batch.assert_not_called()


@patch("app.repositories.family_repository.get_firestore_client")
def test_ownership_migration_preview_preserves_existing_fields(
    mock_firestore,
):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "updated-family"
    document.to_dict.return_value = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "owner_uid": "dad-456",
        "mom_account_status": "deleted",
        "dad_account_status": "active",
        "ownership_transferred_at": "existing-timestamp",
    }

    db.collection.return_value.stream.return_value = [document]

    result = FamilyRepository.preview_ownership_migration()

    assert result[0]["status"] == "already_updated"
    assert result[0]["proposed_updates"] == {}


@patch("app.repositories.family_repository.get_firestore_client")
def test_ownership_migration_preview_skips_missing_mom_uid(
    mock_firestore,
):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "invalid-family"
    document.to_dict.return_value = {
        "dad_uid": "dad-456",
        "status": "active",
    }

    db.collection.return_value.stream.return_value = [document]

    result = FamilyRepository.preview_ownership_migration()

    assert result[0]["status"] == "skipped"
    assert result[0]["reason"] == "Missing mom_uid."


@patch("app.repositories.family_repository.get_firestore_client")
def test_migration_dry_run_does_not_write(mock_firestore):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "test-family"
    document.reference = MagicMock()

    db.collection.return_value.stream.return_value = [document]

    snapshot = MagicMock()
    snapshot.exists = True
    snapshot.to_dict.return_value = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
    }

    document.reference.get.return_value = snapshot

    result = FamilyRepository.migrate_ownership_fields(
        dry_run=True
    )

    assert result["dry_run"] is True
    assert result["total"] == 1
    assert result["results"][0]["status"] == "would_migrate"

    db.transaction.return_value.update.assert_not_called()


@patch("app.repositories.family_repository.get_firestore_client")
def test_migration_write_mode_updates_missing_fields(mock_firestore):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "test-family"
    document.reference = MagicMock()

    db.collection.return_value.stream.return_value = [document]

    snapshot = MagicMock()
    snapshot.exists = True
    snapshot.to_dict.return_value = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
    }

    document.reference.get.return_value = snapshot

    transaction = MagicMock()
    db.transaction.return_value = transaction

    result = FamilyRepository.migrate_ownership_fields(
        dry_run=False
    )

    assert result["dry_run"] is False
    assert result["results"][0]["status"] == "migrated"

    transaction.update.assert_called_once()

    updates = transaction.update.call_args.args[1]

    assert updates["owner_uid"] == "mom-123"
    assert updates["mom_account_status"] == "active"
    assert updates["dad_account_status"] == "active"
    assert updates["ownership_transferred_at"] is None




@patch("app.repositories.family_repository.get_firestore_client")
def test_migration_preserves_existing_owner_in_write_mode(
    mock_firestore,
):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "transferred-family"
    document.reference = MagicMock()

    db.collection.return_value.stream.return_value = [document]

    snapshot = MagicMock()
    snapshot.exists = True
    snapshot.to_dict.return_value = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "owner_uid": "dad-456",
        "mom_account_status": "deleted",
        "dad_account_status": "active",
    }

    document.reference.get.return_value = snapshot

    result = FamilyRepository.migrate_ownership_fields(
        dry_run=False
    )

    assert result["results"][0]["status"] == "migrated"

    updates = db.transaction.return_value.update.call_args.args[1]

    assert "owner_uid" not in updates
    assert "mom_account_status" not in updates
    assert "dad_account_status" not in updates

    assert updates["ownership_transferred_at"] is None


@patch("app.repositories.family_repository.get_firestore_client")
def test_migration_skips_deleted_mom_without_owner(mock_firestore):
    db = MagicMock()
    mock_firestore.return_value = db

    document = MagicMock()
    document.id = "legacy-deleted-family"
    document.reference = MagicMock()

    db.collection.return_value.stream.return_value = [document]

    snapshot = MagicMock()
    snapshot.exists = True
    snapshot.to_dict.return_value = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "mom_account_status": "deleted",
        "dad_account_status": "active",
    }

    document.reference.get.return_value = snapshot

    result = FamilyRepository.migrate_ownership_fields(
        dry_run=False
    )

    assert result["results"][0]["status"] == "skipped"
    assert "manual review required" in (
        result["results"][0]["reason"]
    ).lower()

    db.transaction.return_value.update.assert_not_called()



def test_migration_allows_active_mom_as_owner():
    family = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
    }

    result = FamilyRepository.build_ownership_migration_updates(
        family
    )

    assert result["status"] == "ready"
    assert result["updates"]["owner_uid"] == "mom-123"
    assert result["updates"]["mom_account_status"] == "active"
    assert result["updates"]["dad_account_status"] == "active"


def test_migration_preserves_valid_dad_owner():
    family = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "owner_uid": "dad-456",
        "mom_account_status": "deleted",
        "dad_account_status": "active",
    }

    result = FamilyRepository.build_ownership_migration_updates(
        family
    )

    assert result["status"] == "ready"
    assert "owner_uid" not in result["updates"]


def test_migration_skips_unknown_owner():
    family = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "owner_uid": "unknown-789",
    }

    result = FamilyRepository.build_ownership_migration_updates(
        family
    )

    assert result["status"] == "skipped"
    assert "Inconsistent ownership" in result["reason"]


def test_migration_skips_deleted_mom_without_owner():
    family = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "mom_account_status": "deleted",
        "dad_account_status": "active",
    }

    result = FamilyRepository.build_ownership_migration_updates(
        family
    )

    assert result["status"] == "skipped"
    assert "no owner exists" in result["reason"]


def test_migration_skips_unknown_account_status():
    family = {
        "mom_uid": "mom-123",
        "dad_uid": "dad-456",
        "mom_account_status": "suspended",
    }

    result = FamilyRepository.build_ownership_migration_updates(
        family
    )

    assert result["status"] == "skipped"
    assert "Unknown Mom account status" in result["reason"]
