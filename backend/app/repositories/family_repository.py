from datetime import datetime, timezone
from datetime import timedelta

from app.services.firebase import get_firestore_client
from google.cloud import firestore

class FamilyRepository:

    FAMILY_COLLECTION = "families"
    INVITATION_COLLECTION = "family_invitations"
    OWNERSHIP_AUDIT_COLLECTION = "family_ownership_audits"

    @staticmethod
    def get_family_by_mom_uid(mom_uid: str):
        db = get_firestore_client()

        documents = (
            db.collection(FamilyRepository.FAMILY_COLLECTION)
            .where("mom_uid", "==", mom_uid)
            .limit(1)
            .stream()
        )

        for document in documents:
            return {
                "family_id": document.id,
                **document.to_dict(),
            }

        return None

    @staticmethod
    def get_family_by_dad_uid(dad_uid: str):
        db = get_firestore_client()

        documents = (
            db.collection(FamilyRepository.FAMILY_COLLECTION)
            .where("dad_uid", "==", dad_uid)
            .limit(1)
            .stream()
        )

        for document in documents:
            return {
                "family_id": document.id,
                **document.to_dict(),
            }

        return None

    @staticmethod
    def create_family(mom_uid: str, partner_email: str):
        db = get_firestore_client()

        family_ref = db.collection(
            FamilyRepository.FAMILY_COLLECTION
        ).document()

        invitation_ref = db.collection(
            FamilyRepository.INVITATION_COLLECTION
        ).document()

        now = datetime.now(timezone.utc)

        
        family_data = {
            "mom_uid": mom_uid,
            "dad_uid": None,
            "owner_uid": mom_uid,
            "mom_account_status": "active",
            "dad_account_status": "not_linked",
            "ownership_transferred_at": None,
            "status": "pending",
            "created_at": now,
        }


        invitation_data = {
            "family_id": family_ref.id,
            "partner_email": partner_email.lower().strip(),
            "status": "pending",
            "created_at": now,
            "expires_at": now + timedelta(days=7),
            "created_by_uid": mom_uid,
        }

        batch = db.batch()
        batch.set(family_ref, family_data)
        batch.set(invitation_ref, invitation_data)
        batch.commit()

        
        return {
            "family_id": family_ref.id,
            "invitation_id": invitation_ref.id,
            "mom_uid": mom_uid,
            "dad_uid": None,
            "owner_uid": mom_uid,
            "mom_account_status": "active",
            "dad_account_status": "not_linked",
            "ownership_transferred_at": None,
            "status": "pending",
            "created_at": now,
        }


    @staticmethod
    def get_pending_invitation_by_email(email: str):
        db = get_firestore_client()

        invitations = (
            db.collection(FamilyRepository.INVITATION_COLLECTION)
            .where("partner_email", "==", email.lower().strip())
            .where("status", "==", "pending")
            .limit(1)
            .stream()
        )

        for invitation in invitations:
            data = invitation.to_dict()
            expires_at = data.get("expires_at")
            if expires_at and expires_at <= datetime.now(timezone.utc):
                invitation.reference.update({
                    "status": "expired",
                    "expired_at": datetime.now(timezone.utc),
                })
                continue
            return {
                "invitation_id": invitation.id,
                **data,
            }

        return None

    @staticmethod
    def reject_pending_invitation(email: str, dad_uid: str):
        db = get_firestore_client()
        invitation = FamilyRepository.get_pending_invitation_by_email(email)
        if not invitation:
            return None
        invitation_ref = db.collection(
            FamilyRepository.INVITATION_COLLECTION
        ).document(invitation["invitation_id"])
        latest = invitation_ref.get()
        if not latest.exists:
            return None
        data = latest.to_dict()
        if data.get("status") != "pending" or data.get("partner_email", "").lower() != email.lower():
            return None
        now = datetime.now(timezone.utc)
        invitation_ref.update({
            "status": "rejected",
            "rejected_by": dad_uid,
            "rejected_at": now,
        })
        return {"invitation_id": invitation["invitation_id"], "status": "rejected"}


    @staticmethod
    def accept_invitation(invitation_id: str, dad_uid: str):
        db = get_firestore_client()

        invitation_ref = (
            db.collection(FamilyRepository.INVITATION_COLLECTION)
            .document(invitation_id)
        )

        invitation_doc = invitation_ref.get()

        if not invitation_doc.exists:
            return None

        invitation = invitation_doc.to_dict()

        if invitation.get("status") != "pending":
            return None

        family_id = invitation.get("family_id")

        family_ref = (
            db.collection(FamilyRepository.FAMILY_COLLECTION)
            .document(family_id)
        )

        family_doc = family_ref.get()

        if not family_doc.exists:
            return None

        family = family_doc.to_dict()

        if family.get("dad_uid") is not None:
            return None

        if family.get("status") != "pending":
            return None

        if family.get("mom_account_status", "active") != "active":
            return None

        now = datetime.now(timezone.utc)

        batch = db.batch()

        
        batch.update(
            family_ref,
            {
                "dad_uid": dad_uid,
                "owner_uid": family.get("owner_uid", family.get("mom_uid")),
                "mom_account_status": family.get(
                    "mom_account_status", "active"
                ),
                "dad_account_status": "active",
                "ownership_transferred_at": family.get(
                    "ownership_transferred_at"
                ),
                "status": "active",
                "updated_at": now,
            },
        )


        batch.update(
            invitation_ref,
            {
                "status": "accepted",
                "accepted_by": dad_uid,
                "accepted_at": now,
            },
        )

        dad_ref = db.collection("users").document(dad_uid)

        batch.update(
            dad_ref,
            {
                "family_id": family_id,
                "updated_at": now,
            },
        )

        batch.commit()

        return {
            "family_id": family_id,
            "mom_uid": family.get("mom_uid"),
            "dad_uid": dad_uid,
            "owner_uid": family.get("owner_uid", family.get("mom_uid")),
            "mom_account_status": family.get(
            "mom_account_status", "active"
            ),
            "dad_account_status": "active",
            "ownership_transferred_at": family.get(
                "ownership_transferred_at"
            ),
            "status": "active"
          }

    @staticmethod
    def get_family(family_id: str):
        db = get_firestore_client()

        document = (
            db.collection(FamilyRepository.FAMILY_COLLECTION)
            .document(family_id)
            .get()
        )

        if not document.exists:
            return None

        return {
            "family_id": document.id,
            **document.to_dict(),
        }

    @staticmethod
    def transfer_ownership_to_dad(
        family_id: str,
        mom_uid: str,
        dad_uid: str,
        reason: str = "mom_account_deleted",
    ):
        db = get_firestore_client()
        family_ref = db.collection(FamilyRepository.FAMILY_COLLECTION).document(family_id)
        audit_ref = db.collection(FamilyRepository.OWNERSHIP_AUDIT_COLLECTION).document()
        transaction = db.transaction()
        now = datetime.now(timezone.utc)

        @firestore.transactional
        def _transfer(transaction):
            snapshot = family_ref.get(transaction=transaction)
            if not snapshot.exists:
                raise ValueError("Family not found.")

            family = snapshot.to_dict()
            if family.get("mom_uid") != mom_uid:
                raise ValueError("Mom UID does not match family record.")

            current_owner = family.get("owner_uid", mom_uid)
            if current_owner == dad_uid and family.get("mom_account_status") == "deleted":
                return {
                    "family_id": family_id,
                    "owner_uid": dad_uid,
                    "already_transferred": True,
                    "ownership_transferred_at": family.get("ownership_transferred_at"),
                }

            if current_owner != mom_uid:
                raise ValueError("Invalid current family owner for transfer.")

            if family.get("dad_uid") != dad_uid or family.get("dad_account_status") != "active":
                raise ValueError("Dad is not an active family member.")

            transaction.update(
                family_ref,
                {
                    "owner_uid": dad_uid,
                    "mom_account_status": "deleted",
                    "ownership_transferred_at": now,
                    "ownership_transfer_reason": reason,
                    "updated_at": now,
                },
            )
            transaction.set(
                audit_ref,
                {
                    "family_id": family_id,
                    "previous_owner_uid": mom_uid,
                    "new_owner_uid": dad_uid,
                    "reason": reason,
                    "transferred_at": now,
                },
            )
            return {
                "family_id": family_id,
                "owner_uid": dad_uid,
                "already_transferred": False,
                "ownership_transferred_at": now,
            }

        return _transfer(transaction)

    @staticmethod
    def mark_mom_deleted_without_transfer(
        family_id: str,
        mom_uid: str,
        retention_days: int = 90,
    ):
        db = get_firestore_client()
        family_ref = db.collection(FamilyRepository.FAMILY_COLLECTION).document(family_id)
        transaction = db.transaction()
        now = datetime.now(timezone.utc)

        @firestore.transactional
        def _archive(transaction):
            snapshot = family_ref.get(transaction=transaction)
            if not snapshot.exists:
                return None

            family = snapshot.to_dict()
            if family.get("mom_uid") != mom_uid:
                raise ValueError("Mom UID does not match family record.")

            transaction.update(
                family_ref,
                {
                    "mom_account_status": "deleted",
                    "status": "archived",
                    "retention_policy": "retain_pending_approval",
                    "retention_days": retention_days,
                    "archived_at": now,
                    "updated_at": now,
                },
            )
            return {
                "family_id": family_id,
                "status": "archived",
                "mom_account_status": "deleted",
            }

        return _archive(transaction)

    @staticmethod
    def deactivate_dad_membership(
        family_id: str,
        dad_uid: str,
        retention_days: int = 90,
    ):
        db = get_firestore_client()
        family_ref = db.collection(FamilyRepository.FAMILY_COLLECTION).document(family_id)
        transaction = db.transaction()
        now = datetime.now(timezone.utc)

        @firestore.transactional
        def _deactivate(transaction):
            snapshot = family_ref.get(transaction=transaction)
            if not snapshot.exists:
                return None

            family = snapshot.to_dict()
            if family.get("dad_uid") != dad_uid:
                raise ValueError("Dad UID does not match family record.")

            updates = {
                "dad_account_status": "deleted",
                "dad_deleted_at": now,
                "updated_at": now,
            }
            if family.get("mom_account_status") == "deleted":
                updates.update(
                    {
                        "status": "archived",
                        "retention_policy": "retain_pending_approval",
                        "retention_days": retention_days,
                        "archived_at": now,
                    }
                )

            transaction.update(family_ref, updates)
            return {
                "family_id": family_id,
                "dad_account_status": "deleted",
                "status": updates.get("status", family.get("status")),
            }

        return _deactivate(transaction)


    @staticmethod
    def build_ownership_migration_updates(family: dict):
        mom_uid = family.get("mom_uid")
        dad_uid = family.get("dad_uid")
        owner_uid = family.get("owner_uid")

        mom_status = family.get("mom_account_status", "active")
        dad_status = family.get(
            "dad_account_status",
            "active" if dad_uid else "not_linked",
        )

        if not mom_uid:
            return {
                "status": "skipped",
                "reason": "Missing mom_uid.",
                "updates": {},
            }

        if mom_status not in ("active", "deleted"):
            return {
                "status": "skipped",
                "reason": "Unknown Mom account status.",
                "updates": {},
            }

        if dad_status not in ("active", "deleted", "not_linked"):
            return {
                "status": "skipped",
                "reason": "Unknown Dad account status.",
                "updates": {},
            }

        if owner_uid:
            valid_mom_owner = (
                owner_uid == mom_uid
                and mom_status == "active"
            )

            valid_dad_owner = (
                dad_uid is not None
                and owner_uid == dad_uid
                and mom_status == "deleted"
                and dad_status == "active"
            )

            if not (valid_mom_owner or valid_dad_owner):
                return {
                    "status": "skipped",
                    "reason": "Inconsistent ownership; manual review required.",
                    "updates": {},
                }

        elif mom_status == "deleted":
            return {
                "status": "skipped",
                "reason": "Mom is deleted and no owner exists; manual review required.",
                "updates": {},
            }

        updates = {}

        if not owner_uid:
            updates["owner_uid"] = mom_uid

        if "mom_account_status" not in family:
            updates["mom_account_status"] = "active"

        if "dad_account_status" not in family:
            updates["dad_account_status"] = dad_status

        if "ownership_transferred_at" not in family:
            updates["ownership_transferred_at"] = None

        return {
            "status": "ready" if updates else "already_updated",
            "reason": None,
            "updates": updates,
        }


    @staticmethod
    def preview_ownership_migration():
        db = get_firestore_client()

        documents = (
            db.collection(FamilyRepository.FAMILY_COLLECTION)
            .stream()
        )

        results = []

        for document in documents:
            family = document.to_dict()

            migration = (
                FamilyRepository.build_ownership_migration_updates(family)
            )

            if migration["status"] == "skipped":
                results.append({
                    "family_id": document.id,
                    "status": "skipped",
                    "reason": migration["reason"],
                })

            elif migration["status"] == "already_updated":
                results.append({
                    "family_id": document.id,
                    "status": "already_updated",
                    "proposed_updates": {},
                })

            else:
                results.append({
                    "family_id": document.id,
                    "status": "needs_migration",
                    "proposed_updates": migration["updates"],
                })

        return results

   
    
    @staticmethod
    def migrate_ownership_fields(dry_run: bool = True):
        db = get_firestore_client()

        documents = (
            db.collection(FamilyRepository.FAMILY_COLLECTION)
            .stream()
        )

        results = []

        for document in documents:
            family_ref = document.reference
            transaction = db.transaction()

            @firestore.transactional
            def migrate(transaction):
                snapshot = family_ref.get(
                    transaction=transaction
                )

                if not snapshot.exists:
                    return {
                        "status": "skipped",
                        "reason": "Family no longer exists.",
                    }

                family = snapshot.to_dict()

                migration = (
                    FamilyRepository.build_ownership_migration_updates(
                        family
                    )
                )

                if migration["status"] == "skipped":
                    return {
                        "status": "skipped",
                        "reason": migration["reason"],
                    }

                if migration["status"] == "already_updated":
                    return {
                        "status": "already_updated",
                        "proposed_updates": {},
                    }

                updates = migration["updates"]

                if not dry_run:
                    transaction.update(family_ref, updates)

                return {
                    "status": (
                        "would_migrate" if dry_run else "migrated"
                    ),
                    "proposed_updates": updates,
                }

            result = migrate(transaction)

            results.append({
                "family_id": document.id,
                **result,
            })

        return {
            "dry_run": dry_run,
            "total": len(results),
            "results": results,
        }
