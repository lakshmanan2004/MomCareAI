from datetime import datetime, timezone

from app.services.firebase import get_firestore_client


class SharingRepository:

    COLLECTION = "family_sharing"

    @staticmethod
    def get_permissions(family_id: str):
        db = get_firestore_client()

        document = (
            db.collection(SharingRepository.COLLECTION)
            .document(family_id)
            .get()
        )

        if not document.exists:
            return None

        return document.to_dict()

    @staticmethod
    def create_default_permissions(family_id: str):
        db = get_firestore_client()

        permissions = {
            "baby_development": False,
            "appointments": False,
            "mood_updates": False,
            "kick_count": False,
            "health_records": False,
            "nutrition_updates": False,
            "updated_at": datetime.now(timezone.utc),
            "pregnancy_profile": False,
        }

        db.collection(
            SharingRepository.COLLECTION
        ).document(family_id).set(permissions)

        return permissions

    @staticmethod
    def update_permissions(
        family_id: str,
        update_data: dict,
    ):
        db = get_firestore_client()

        update_data["updated_at"] = datetime.now(timezone.utc)

        db.collection(
            SharingRepository.COLLECTION
        ).document(family_id).update(update_data)

        return SharingRepository.get_permissions(family_id)