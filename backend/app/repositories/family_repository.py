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
    def create_family(
        mom_uid: str,
        partner_email: str,
        existing_id=None,
        invite_code_hash: str | None = None,
    ):
        db = get_firestore_client()
        family_ref = db.collection("families").document(existing_id)
        invitations = db.collection("family_invitations")
        invite = invitations.document()
        mom = db.collection("users").document(mom_uid)
        email = partner_email.lower().strip()

        @firestore.transactional
        def create(tx):
            profile = mom.get(transaction=tx).to_dict() or {}
            if profile.get("role") != "mom" or profile.get("family_id") not in (None, existing_id):
                return None
            now = datetime.now(timezone.utc)
            family = {
                "mom_uid": mom_uid, "owner_uid": mom_uid, "dad_uid": None,
                "mom_account_status": "active", "dad_account_status": "not_linked",
                "ownership_transferred_at": None, "status": "active", "created_at": now,
            }
            if existing_id:
                family = family_ref.get(transaction=tx).to_dict() or {}
                if (family.get("mom_uid") != mom_uid or family.get("owner_uid", mom_uid) != mom_uid
                        or family.get("mom_account_status", "active") != "active"
                        or family.get("status") not in ("active", "pending")):
                    return None
                if email and family.get("dad_uid"):
                    return None
            expired = {}
            if email:
                for field, value in (("family_id", family_ref.id), ("partner_email", email)):
                    query = invitations.where(field, "==", value).where("status", "==", "pending")
                    for doc in query.stream(transaction=tx):
                        if not FamilyRepository._expired(doc.to_dict(), now):
                            return None
                        expired[doc.id] = doc.reference
                for ref in expired.values():
                    tx.update(ref, {"status": "expired", "expired_at": now})
                tx.create(invite, {
                    "family_id": family_ref.id, "partner_email": email,
                    "status": "pending", "created_at": now,
                    "expires_at": now + timedelta(days=7), "created_by_uid": mom_uid,
                    "invite_code_hash": invite_code_hash,
                    "code_attempts": 0,
                })
            # Mom can use her own profile independently of Dad's invitation.
            if existing_id:
                tx.update(family_ref, {"status": "active"})
            else:
                tx.create(family_ref, family)
            tx.update(mom, {"family_id": family_ref.id, "updated_at": now})
            return {**family, "family_id": family_ref.id, "status": "active",
                    "invitation_id": invite.id if email else None}

        return create(db.transaction())

    @staticmethod
    def _expired(data, now):
        expiry = data.get("expires_at")
        if not expiry and data.get("created_at"):
            expiry = data["created_at"] + timedelta(days=7)
        return not expiry or expiry <= now

    @staticmethod
    def get_pending_invitation_by_email(email: str):
        return FamilyRepository._pending("partner_email", email.lower().strip())

    @staticmethod
    def get_pending_invitation_by_mom(uid):
        return FamilyRepository._pending("created_by_uid", uid)

    @staticmethod
    def _pending(field, value):
        db = get_firestore_client()
        query = (db.collection("family_invitations")
                 .where(field, "==", value)
                 .where("status", "==", "pending"))
        for doc in query.stream():
            data = doc.to_dict()
            if not FamilyRepository._expired(data, datetime.now(timezone.utc)):
                return {**data, "invitation_id": doc.id}
        return None

    @staticmethod
    def update_invitation_code_hash(invitation_id: str, invite_code_hash: str):
        db = get_firestore_client()
        db.collection("family_invitations").document(invitation_id).update({
            "invite_code_hash": invite_code_hash,
            "code_attempts": 0,
            "updated_at": datetime.now(timezone.utc),
        })

    @staticmethod
    def increment_code_attempts(invitation_id: str, max_attempts: int = 5) -> int:
        """Atomically increment failed invite-code attempts inside a Firestore transaction."""
        db = get_firestore_client()
        ref = db.collection("family_invitations").document(invitation_id)

        @firestore.transactional
        def _bump(tx):
            snap = ref.get(transaction=tx)
            data = snap.to_dict() if snap.exists else None
            if not data or data.get("status") != "pending":
                return max_attempts
            now = datetime.now(timezone.utc)
            if FamilyRepository._expired(data, now):
                tx.update(ref, {"status": "expired", "expired_at": now})
                return max_attempts
            current = int(data.get("code_attempts") or 0)
            if current >= max_attempts:
                return current
            next_count = current + 1
            updates = {
                "code_attempts": next_count,
                "updated_at": now,
            }
            if next_count >= max_attempts:
                updates["status"] = "locked"
                updates["locked_at"] = now
            tx.update(ref, updates)
            return next_count

        return _bump(db.transaction())

    @staticmethod
    def cancel_pending_invitation(mom_uid: str):
        invitation = FamilyRepository.get_pending_invitation_by_mom(mom_uid)
        if not invitation:
            return None
        db = get_firestore_client()
        ref = db.collection("family_invitations").document(
            invitation["invitation_id"]
        )
        now = datetime.now(timezone.utc)
        ref.update({"status": "cancelled", "updated_at": now})
        return {**invitation, "status": "cancelled", "updated_at": now}

    @staticmethod
    def reject_pending_invitation(email: str, dad_uid: str, invitation_id=None):
        invitation = FamilyRepository.get_pending_invitation_by_email(email)
        if invitation and (not invitation_id or invitation_id == invitation["invitation_id"]):
            return FamilyRepository._respond(invitation["invitation_id"], dad_uid, email, False)

    @staticmethod
    def accept_invitation(invitation_id: str, dad_uid: str, email: str):
        return FamilyRepository._respond(invitation_id, dad_uid, email, True)

    @staticmethod
    def _respond(invitation_id, dad_uid, email, accept):
        db = get_firestore_client()
        invite = db.collection("family_invitations").document(invitation_id)

        @firestore.transactional
        def respond(tx):
            data = invite.get(transaction=tx).to_dict() or {}
            if data.get("status") != "pending" or data.get("partner_email") != email.lower().strip():
                return None
            now = datetime.now(timezone.utc)
            if FamilyRepository._expired(data, now):
                tx.update(invite, {"status": "expired", "expired_at": now})
                return None
            if not accept:
                tx.update(invite, {"status": "rejected", "rejected_by": dad_uid, "rejected_at": now})
                return {"invitation_id": invitation_id, "status": "rejected"}
            fid = data["family_id"]
            ref = db.collection("families").document(fid)
            family = ref.get(transaction=tx).to_dict() or {}
            dad = db.collection("users").document(dad_uid)
            profile = dad.get(transaction=tx).to_dict() or {}
            mom = family.get("mom_uid")
            if (not mom or mom != data.get("created_by_uid") or family.get("dad_uid")
                    or family.get("owner_uid", mom) != mom or family.get("status") not in ("active", "pending")
                    or family.get("mom_account_status", "active") != "active"
                    or profile.get("role") != "dad" or profile.get("family_id")):
                return None
            changes = {"link_id": invitation_id, "dad_uid": dad_uid, "owner_uid": mom, "mom_account_status": "active",
                       "dad_account_status": "active", "ownership_transferred_at": None,
                       "status": "active", "updated_at": now}
            tx.update(ref, changes)
            tx.update(invite, {"status": "accepted", "accepted_by": dad_uid, "accepted_at": now})
            tx.update(dad, {"family_id": fid, "updated_at": now})
            tx.update(db.collection("users").document(mom), {"family_id": fid})
            return {"family_id": fid, "mom_uid": mom, **changes}

        return respond(db.transaction())

    @staticmethod
    def unlink(family_id, uid):
        db = get_firestore_client()
        ref = db.collection("families").document(family_id)

        @firestore.transactional
        def detach(tx):
            family = ref.get(transaction=tx).to_dict() or {}
            mom, dad = family.get("mom_uid"), family.get("dad_uid")
            if (not mom or not dad or uid not in (mom, dad) or family.get("status") != "active"
                    or family.get("owner_uid", mom) != mom
                    or family.get("mom_account_status", "active") != "active"
                    or family.get("dad_account_status", "active") != "active"):
                return False
            user = db.collection("users").document(dad)
            if (user.get(transaction=tx).to_dict() or {}).get("family_id") != family_id:
                return False
            now = datetime.now(timezone.utc)
            tx.update(ref, {"link_id": None, "dad_uid": None, "dad_account_status": "not_linked", "updated_at": now})
            tx.update(user, {"family_id": None, "updated_at": now})
            tx.delete(db.collection("family_sharing").document(family_id))
            return True

        return detach(db.transaction())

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
