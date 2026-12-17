from google.api_core.exceptions import AlreadyExists, NotFound

from app.services.firebase import get_firestore_client


class AppointmentRepository:
    @staticmethod
    def collection(uid):
        return get_firestore_client().collection("users").document(uid).collection("appointments")

    @staticmethod
    def all(uid):
        return [doc.to_dict() for doc in AppointmentRepository.collection(uid).stream()]

    @staticmethod
    def create(uid, data):
        ref = AppointmentRepository.collection(uid).document(data["id"])
        try:
            ref.create(data)
            return True
        except AlreadyExists:
            return ref.get().to_dict() == data

    @staticmethod
    def update(uid, data):
        try:
            AppointmentRepository.collection(uid).document(data["id"]).update(data)
            return True
        except NotFound:
            return False

    @staticmethod
    def remove(uid, appointment_id):
        AppointmentRepository.collection(uid).document(appointment_id).delete()

    @staticmethod
    def clear(uid):
        for doc in AppointmentRepository.collection(uid).stream():
            doc.reference.delete()
