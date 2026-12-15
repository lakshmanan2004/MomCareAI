
from datetime import datetime, timezone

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

            if snapshot.exists:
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

        profile_ref.update(update_data)

        return PregnancyRepository.get_profile(family_id)
