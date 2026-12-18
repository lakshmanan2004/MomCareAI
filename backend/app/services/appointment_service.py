from fastapi import HTTPException

from app.repositories.appointment_repository import AppointmentRepository
from app.services.sharing_service import SharingService


class AppointmentService:
    @staticmethod
    def list_for(user):
        uid = user["uid"]
        shared = user["role"] == "dad"
        if shared:
            fid = user.get("family_id")
            if not fid:
                return []
            family = SharingService.verify_family_membership(fid, uid)
            if (family.get("dad_uid") != uid or family.get("mom_account_status", "active") != "active"
                    or not SharingService.get_permissions(fid, user).get("appointments")):
                return []
            uid = family["mom_uid"]
        items = AppointmentRepository.all(uid)
        if shared:
            # Personal notes and reminder settings stay private.
            items = [{key: row[key] for key in ("id", "date_time", "doctor_name", "hospital_name", "type", "status")}
                     for row in items if row["status"] == "upcoming"]
        return sorted(items, key=lambda row: row["date_time"])

    @staticmethod
    def save(uid, appointment, existing_id=None):
        data = appointment.document()
        if existing_id is not None:
            if existing_id != appointment.id or not AppointmentRepository.update(uid, data):
                raise HTTPException(404, "Appointment not found.")
        elif not AppointmentRepository.create(uid, data):
            raise HTTPException(409, "This appointment was already saved. Refresh and try again.")
        # Appointment persistence is authoritative; remote delivery is best effort.
        try:
            from app.repositories.user_repository import UserRepository
            from app.repositories.family_repository import FamilyRepository
            from app.services.fcm_sender import send_to_user
            profile = UserRepository.get_user(uid) or {}
            family = FamilyRepository.get_family(profile.get("family_id")) if profile.get("family_id") else None
            dad_uid = (family or {}).get("dad_uid")
            if dad_uid and SharingService.get_permissions(profile["family_id"], {"uid": dad_uid}).get("appointments"):
                send_to_user(
                    dad_uid,
                    category="appointments",
                    title="Appointment update",
                    body="A shared appointment was updated.",
                    data={"route": "home", "event_id": f"appointment:{appointment.id}"},
                )
        except Exception:
            pass
        return data
