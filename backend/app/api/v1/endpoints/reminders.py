from fastapi import APIRouter, Depends, Path

from app.core.security import require_role
from app.repositories.reminder_repository import ReminderRepository
from app.services.appointment_service import AppointmentService
from app.schemas.reminders import Reminder
from app.services.reminder_service import ReminderService

router = APIRouter(tags=["Reminders"])


@router.get("/reminders")
def reminders(user: dict = Depends(require_role("mom"))):
    appointment_items = [
        {"appointment_id": item["id"], "remind_at": item["remind_at"]}
        for item in AppointmentService.list_for(user)
        if item.get("remind_at")
    ]
    return {"reminders": appointment_items + ReminderService.list_for(user["uid"])}


@router.post("/reminders", status_code=201)
def create(request: Reminder, user: dict = Depends(require_role("mom"))):
    return {"reminder": ReminderService.save(user["uid"], request)}


@router.patch("/reminders/{reminder_id}")
def update(reminder_id: str, request: Reminder, user: dict = Depends(require_role("mom"))):
    return {"reminder": ReminderService.save(user["uid"], request, reminder_id)}


@router.delete("/reminders/{reminder_id}")
def remove(
    reminder_id: str = Path(pattern=r"^rem_[a-zA-Z0-9_-]{1,80}$"),
    user: dict = Depends(require_role("mom")),
):
    ReminderRepository.remove(user["uid"], reminder_id)
    return {"success": True}
