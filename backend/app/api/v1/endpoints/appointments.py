from fastapi import APIRouter, Depends, Path

from app.core.security import require_role
from app.repositories.appointment_repository import AppointmentRepository
from app.schemas.appointments import Appointment
from app.services.appointment_service import AppointmentService

router = APIRouter(tags=["Appointments"])


@router.get("/appointments")
def appointments(user: dict = Depends(require_role("mom", "dad"))):
    return {"appointments": AppointmentService.list_for(user)}


@router.get("/reminders")
def reminders(user: dict = Depends(require_role("mom"))):
    return {"reminders": [{"appointment_id": a["id"], "remind_at": a["remind_at"]}
                          for a in AppointmentService.list_for(user) if a.get("remind_at")]}


@router.post("/appointments", status_code=201)
def create(request: Appointment, user: dict = Depends(require_role("mom"))):
    return {"appointment": AppointmentService.save(user["uid"], request)}


@router.patch("/appointments/{appointment_id}")
def update(appointment_id: str, request: Appointment, user: dict = Depends(require_role("mom"))):
    return {"appointment": AppointmentService.save(user["uid"], request, appointment_id)}


@router.delete("/appointments/{appointment_id}")
def remove(appointment_id: str = Path(pattern=r"^appt_[a-zA-Z0-9_-]{1,80}$"),
           user: dict = Depends(require_role("mom"))):
    AppointmentRepository.remove(user["uid"], appointment_id)
    return {"success": True}
