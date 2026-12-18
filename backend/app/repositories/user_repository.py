
from datetime import datetime, timezone

from app.repositories.appointment_repository import AppointmentRepository
from app.services.firebase import get_firestore_client
from google.api_core.exceptions import AlreadyExists

class UserRepository:

    COLLECTION = "users"

    @staticmethod
    def create_user(uid: str, profile_data: dict):
        db = get_firestore_client()

        now = datetime.now(timezone.utc)

        user_data = {
            **profile_data,
            "uid": uid,
            "created_at": now,
            "updated_at": now,
        }

        db.collection(UserRepository.COLLECTION).document(
            uid
        ).set(user_data)

        return user_data

    @staticmethod
    def get_user(uid: str):
        db = get_firestore_client()

        document = (
            db.collection(UserRepository.COLLECTION)
            .document(uid)
            .get()
        )

        if not document.exists:
            return None

        return document.to_dict()

    @staticmethod
    def delete_user(uid: str):
        db = get_firestore_client()

        document = (
            db.collection(UserRepository.COLLECTION)
            .document(uid)
        )

        if not document.get().exists:
            return False

        from app.services import memory_media
        for item in document.collection("memory_files").stream():
            memory_media.remove(document, item.id)
        AppointmentRepository.clear(uid)
        from app.repositories.reminder_repository import ReminderRepository
        ReminderRepository.clear(uid)
        from app.repositories.device_token_repository import DeviceTokenRepository
        DeviceTokenRepository.revoke_all(uid)
        for item in document.collection("care").stream():
            item.reference.delete()
        document.delete()
        return True

    @staticmethod
    def update_user(uid: str, update_data: dict):
        db = get_firestore_client()

        update_data["updated_at"] = datetime.now(timezone.utc)

        document = (
            db.collection(UserRepository.COLLECTION)
            .document(uid)
        )

        if not document.get().exists:
            return None

        document.update(update_data)

        return document.get().to_dict()


    
    @staticmethod
    def create_deletion_request(uid: str):
        db = get_firestore_client()

        now = datetime.now(timezone.utc)

        request_data = {
            "uid": uid,
            "status": "pending",
            "auth_deleted": False,
            "cleanup_completed": False,
            "created_at": now,
            "updated_at": now,
            "error": None,
        }

        document = (
            db.collection("account_deletion_requests")
            .document(uid)
        )

        try:
            document.create(request_data)
            return request_data

        except AlreadyExists:
            existing_request = document.get()

            if existing_request.exists:
                return existing_request.to_dict()

            raise


    @staticmethod
    def get_deletion_request(uid: str):
        db = get_firestore_client()

        document = (
            db.collection("account_deletion_requests")
            .document(uid)
            .get()
        )

        if not document.exists:
            return None

        return document.to_dict()

    
    @staticmethod
    def update_deletion_request(uid: str, update_data: dict):
        db = get_firestore_client()

        document = (
            db.collection("account_deletion_requests")
            .document(uid)
        )

        update_data = {
            **update_data,
            "updated_at": datetime.now(timezone.utc),
        }

        document.update(update_data)

        return document.get().to_dict()

