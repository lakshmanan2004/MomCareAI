
from datetime import date, datetime, timezone

from google.cloud import firestore

from app.services.firebase import get_firestore_client


class PregnancyRepository:

    COLLECTION = "pregnancy_profiles"

    @staticmethod
    def get_profile(family_id: str):
        db = get_firestore_client()

        document = (
            db.collection(PregnancyRepository.COLLECTION)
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
    def create_profile(family_id: str, profile_data: dict):
        db = get_firestore_client()

        now = datetime.now(timezone.utc)

        # Convert Python date objects to ISO strings
        firestore_data = {
            key: value.isoformat()
            if hasattr(value, "isoformat")
            and not isinstance(value, datetime)
            else value
            for key, value in profile_data.items()
        }

        firestore_data["created_at"] = now
        firestore_data["updated_at"] = now

        profile_ref = (
            db.collection(PregnancyRepository.COLLECTION)
            .document(family_id)
        )

        transaction = db.transaction()

        @firestore.transactional
        def create_if_not_exists(transaction):
            snapshot = profile_ref.get(transaction=transaction)

            family = db.collection("families").document(family_id).get(transaction=transaction).to_dict()
            owner = db.collection("users").document(family["mom_uid"]).get(transaction=transaction).to_dict()
            if not owner or owner.get("actual_delivery_date") or snapshot.exists:
                return False

            transaction.create(profile_ref, firestore_data)

            return True

        created = create_if_not_exists(transaction)

        if not created:
            return None

        return {
            "family_id": family_id,
            **firestore_data,
        }

    @staticmethod
    def update_profile(family_id: str, update_data: dict):
        db = get_firestore_client()

        update_data["updated_at"] = datetime.now(timezone.utc)

        profile_ref = (
            db.collection(PregnancyRepository.COLLECTION)
            .document(family_id)
        )

        @firestore.transactional
        def save(tx):
            existing = profile_ref.get(transaction=tx).to_dict()
            if not existing or existing.get("actual_delivery_date"):
                return False
            tx.update(profile_ref, update_data)
            return True

        if not save(db.transaction()):
            return None

        return PregnancyRepository.get_profile(family_id)


    @staticmethod
    def confirm_delivery(uid, delivered):
        db = get_firestore_client()
        user = db.collection("users").document(uid)

        @firestore.transactional
        def confirm(tx):
            profile = user.get(transaction=tx).to_dict() or {}
            if profile.get("role") != "mom" or profile.get("deletion_status", "active") != "active":
                return False
            if profile.get("actual_delivery_date"):
                return profile["actual_delivery_date"] == delivered.isoformat()
            fid = profile.get("family_id")
            changes = {"actual_delivery_date": delivered.isoformat(), "updated_at": datetime.now(timezone.utc)}
            if fid:
                family = db.collection("families").document(fid).get(transaction=tx).to_dict() or {}
                if (family.get("mom_uid") != uid or family.get("owner_uid", uid) != uid
                        or family.get("mom_account_status", "active") != "active"):
                    return False
                ref = db.collection(PregnancyRepository.COLLECTION).document(fid)
                pregnancy = ref.get(transaction=tx).to_dict()
                if pregnancy:
                    lmp = pregnancy.get("last_menstrual_period")
                    due = pregnancy.get("expected_due_date")
                    if ((lmp and delivered < date.fromisoformat(lmp))
                            or (due and (date.fromisoformat(due) - delivered).days > 280)):
                        return False
                    tx.update(ref, changes)
            tx.update(user, {**changes, "pregnancy_setup_completed": True})
            return True

        return confirm(db.transaction())

    @staticmethod
    def clear_delivery(uid):
        db = get_firestore_client()
        user = db.collection("users").document(uid)

        @firestore.transactional
        def clear(tx):
            profile = user.get(transaction=tx).to_dict() or {}
            if profile.get("role") != "mom" or profile.get("deletion_status", "active") != "active":
                return False
            changes = {
                "actual_delivery_date": firestore.DELETE_FIELD,
                "updated_at": datetime.now(timezone.utc),
            }
            fid = profile.get("family_id")
            if fid:
                family = db.collection("families").document(fid).get(transaction=tx).to_dict() or {}
                if (family.get("mom_uid") != uid or family.get("owner_uid", uid) != uid
                        or family.get("mom_account_status", "active") != "active"):
                    return False
                ref = db.collection(PregnancyRepository.COLLECTION).document(fid)
                if ref.get(transaction=tx).exists:
                    tx.update(ref, changes)
            tx.update(user, changes)
            return True

        return clear(db.transaction())
