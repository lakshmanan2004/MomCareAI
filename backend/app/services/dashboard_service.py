from datetime import datetime, timedelta, timezone

from fastapi import HTTPException

from app.repositories.vitals_repository import VitalsRepository
from app.schemas.pregnancy import PregnancyProfileResponse
from app.services.family_tasks import list_tasks
from app.services.notifications import notifications
from app.services.appointment_service import AppointmentService
from app.services.reminder_service import ReminderService
from app.services.pregnancy_service import PregnancyService


def dashboard(user, offset):
    fid = user.get("family_id")
    pregnancy = None
    if fid:
        try:
            profile = PregnancyService.get_profile(fid, user, offset)
            if not profile.get("actual_delivery_date"):
                pregnancy = PregnancyProfileResponse.model_validate(profile).model_dump()
        except HTTPException as exc:
            if exc.status_code not in (403, 404):
                raise
    now = datetime.now(timezone.utc)
    appointments = AppointmentService.list_for(user)
    upcoming = [item for item in appointments if item["status"] == "upcoming" and item["date_time"] >= now]
    vitals = []
    if user["role"] == "mom":
        vitals = [{k: row.get(k) for k in ("vital_type", "numeric_value", "systolic", "diastolic", "unit", "recorded_at")}
                  for row in VitalsRepository.list_vitals(user["uid"], limit=3)["vitals"]]
    local_day = (now + timedelta(minutes=offset)).date().isoformat()
    tasks = list_tasks(user, day=local_day)
    reminders = [{"id": a["id"], "remind_at": a["remind_at"]} for a in upcoming if a.get("remind_at")]
    if user["role"] == "mom":
        reminders.extend(ReminderService.list_for(user["uid"]))
    return {"tasks": tasks, **notifications(user, tasks, appointments), "success": True, "role": user["role"], "uid": user["uid"],
            "pregnancy": pregnancy, "appointments": appointments,
            "next_appointment": upcoming[0] if upcoming else None,
            "reminders": reminders,
            "latest_vitals": vitals}
