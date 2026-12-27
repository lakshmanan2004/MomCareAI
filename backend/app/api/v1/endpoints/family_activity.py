from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field

from app.core.security import require_role
from app.repositories.user_repository import UserRepository
from app.services.appointment_service import AppointmentService
from app.services.family_tasks import change_task, list_tasks
from app.services.notifications import notifications

router = APIRouter(tags=["Family activity"])


class TaskTitle(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    title: str = Field(min_length=1, max_length=160)
    notes: str | None = Field(default=None, max_length=500)
    type: Literal["once", "daily"] | None = None
    due_date: str | None = Field(default=None, max_length=10)


class Completion(BaseModel):
    model_config = ConfigDict(extra="forbid")
    completed: bool
    date: str | None = Field(default=None, max_length=10)


class NotificationChange(BaseModel):
    model_config = ConfigDict(extra="forbid")
    ids: list[str] = Field(min_length=1, max_length=200)
    state: Literal["read", "unread", "dismissed"]


class Preferences(BaseModel):
    model_config = ConfigDict(extra="forbid")
    family: bool
    appointments: bool


@router.get("/tasks")
def tasks(date: str | None = None, user: dict = Depends(require_role("mom", "dad"))):
    return {"tasks": list_tasks(user, day=date)}


@router.post("/tasks", status_code=201)
def assign(body: TaskTitle, user: dict = Depends(require_role("mom"))):
    return change_task(
        user,
        title=body.title,
        notes=body.notes,
        task_type=body.type or "once",
        due_date=body.due_date,
    )


@router.patch("/tasks/{task_id}")
def edit(task_id: str, body: TaskTitle, user: dict = Depends(require_role("mom"))):
    return change_task(
        user,
        task_id=task_id,
        title=body.title,
        notes=body.notes,
        task_type=body.type,
        due_date=body.due_date,
    )


@router.post("/tasks/{task_id}/cancel")
def cancel(task_id: str, user: dict = Depends(require_role("mom"))):
    return change_task(user, task_id=task_id, cancel=True)


@router.patch("/tasks/{task_id}/completion")
def complete(task_id: str, body: Completion, user: dict = Depends(require_role("dad"))):
    return change_task(
        user,
        task_id=task_id,
        completed=body.completed,
        day=body.date,
    )


@router.delete("/tasks/{task_id}")
def remove(task_id: str, user: dict = Depends(require_role("mom"))):
    return change_task(user, task_id=task_id)


@router.get("/notifications")
def inbox(user: dict = Depends(require_role("mom", "dad"))):
    visits = AppointmentService.list_for(user) if user["role"] == "mom" else []
    return notifications(user, list_tasks(user), visits)


@router.patch("/notifications")
def update(body: NotificationChange, user: dict = Depends(require_role("mom", "dad"))):
    valid = {item["id"] for item in inbox(user)["notifications"]}
    if not set(body.ids).issubset(valid):
        raise HTTPException(404, "Refresh your notifications.")
    UserRepository.update_user(user["uid"], {"notification_state." + key: body.state for key in body.ids})
    return {"success": True}


@router.patch("/notifications/preferences")
def preferences(body: Preferences, user: dict = Depends(require_role("mom", "dad"))):
    UserRepository.update_user(user["uid"], {"notification_preferences": body.model_dump()})
    return {"success": True}
