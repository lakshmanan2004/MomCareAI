import logging
import uuid
from datetime import date, datetime, timezone

from fastapi import HTTPException
from google.cloud import firestore

from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.services.firebase import get_firestore_client

logger = logging.getLogger(__name__)
MAX_COMPLETED_DATES = 90
MAX_TITLE_LEN = 160
MAX_NOTES_LEN = 500


def normalize_day_key(value: str | None) -> str:
    if value is None:
        return datetime.now(timezone.utc).date().isoformat()
    cleaned = value.strip()
    try:
        return date.fromisoformat(cleaned).isoformat()
    except ValueError as exc:
        raise HTTPException(400, "Invalid date format. Use YYYY-MM-DD.") from exc


def normalize_due_date(value: str | None) -> str | None:
    if value is None:
        return None
    cleaned = value.strip()
    if not cleaned:
        return None
    try:
        return date.fromisoformat(cleaned).isoformat()
    except ValueError as exc:
        raise HTTPException(400, "Invalid due date format. Use YYYY-MM-DD.") from exc


def _normalize_task(raw: dict, day_key: str, *, family: dict | None = None, family_id: str | None = None) -> dict:
    item = dict(raw)
    task_type = item.get("type") if item.get("type") in ("once", "daily") else "once"
    item["type"] = task_type

    raw_status = str(item.get("status") or "").upper()
    if task_type == "daily":
        dates = [str(d) for d in (item.get("completed_dates") or []) if isinstance(d, str)]
        item["completed_dates"] = sorted(set(dates))[-MAX_COMPLETED_DATES:]
        item["due_date"] = None
        if raw_status == "CANCELLED":
            item["status"] = "CANCELLED"
            item["completed"] = False
        else:
            is_done = day_key in item["completed_dates"]
            item["completed"] = is_done
            item["status"] = "COMPLETED" if is_done else "PENDING"
    else:
        item["completed_dates"] = []
        due = item.get("due_date")
        item["due_date"] = str(due).strip() if isinstance(due, str) and due.strip() else None
        if raw_status == "CANCELLED":
            item["status"] = "CANCELLED"
            item["completed"] = False
        elif raw_status == "COMPLETED" or bool(item.get("completed")):
            item["status"] = "COMPLETED"
            item["completed"] = True
        else:
            item["status"] = "PENDING"
            item["completed"] = False

    notes = item.get("notes")
    item["notes"] = str(notes).strip() if isinstance(notes, str) and notes.strip() else None
    # Never fabricate historical timestamps for legacy records.
    if item.get("assigned_at") is None and item.get("created_at") is not None:
        item["assigned_at"] = item["created_at"]
    else:
        item.setdefault("assigned_at", None)
    if item.get("created_at") is None and item.get("assigned_at") is not None:
        item["created_at"] = item["assigned_at"]
    else:
        item.setdefault("created_at", None)

    if item["status"] == "COMPLETED":
        item.setdefault("completed_at", None)
    else:
        item["completed_at"] = None
    if family_id:
        item.setdefault("family_id", family_id)
    if family:
        item.setdefault("created_by", family.get("mom_uid"))
        item.setdefault("assigned_to", family.get("dad_uid"))
    return item


def authorized_link(family, user, owner):
    role = user["role"]
    return (family.get("mom_uid") and family.get("dad_uid") and
            family.get(f"{role}_uid") == user["uid"] and family.get("status") == "active" and
            family.get("owner_uid", family["mom_uid"]) == family["mom_uid"] and
            family.get("mom_account_status", "active") == family.get("dad_account_status", "active") == "active" and
            owner.get("role") == "mom" and owner.get("deletion_status", "active") == "active" and
            (owner.get("privacy_preferences") or {}).get("family_sharing") is not False)


def current_tasks(family, owner, day_key: str | None = None, family_id: str | None = None):
    record = owner.get("family_tasks") or {}
    if record.get("link") != (family.get("link_id") or family.get("dad_uid")):
        return []
    effective_day = day_key or datetime.now(timezone.utc).date().isoformat()
    return [
        _normalize_task(entry, effective_day, family=family, family_id=family_id)
        for entry in record.get("items", [])
    ]


def list_tasks(user, day: str | None = None):
    if not user.get("family_id"):
        return []
    family = FamilyRepository.get_family(user["family_id"]) or {}
    if not family.get("mom_uid") or not family.get("dad_uid"):
        return []
    owner = UserRepository.get_user(family["mom_uid"]) or {}
    if not authorized_link(family, user, owner):
        return []
    day_key = normalize_day_key(day)
    return current_tasks(family, owner, day_key=day_key, family_id=user["family_id"])


def change_task(
    user,
    *,
    title=None,
    notes: str | None = None,
    task_id=None,
    completed=None,
    cancel: bool = False,
    task_type: str | None = None,
    due_date: str | None = None,
    day: str | None = None,
):
    if not user.get("family_id"):
        raise HTTPException(403, "Link a family to share tasks.")
    day_key = normalize_day_key(day)
    cleaned_title = title.strip() if isinstance(title, str) else None
    cleaned_notes = notes.strip() if isinstance(notes, str) else None
    if cleaned_notes is not None and len(cleaned_notes) > MAX_NOTES_LEN:
        raise HTTPException(400, f"Notes must be {MAX_NOTES_LEN} characters or fewer.")
    if cleaned_title is not None and len(cleaned_title) > MAX_TITLE_LEN:
        raise HTTPException(400, f"Task title must be {MAX_TITLE_LEN} characters or fewer.")

    db = get_firestore_client()
    family_id = user["family_id"]
    ref = db.collection("families").document(family_id)

    @firestore.transactional
    def save(tx):
        family = ref.get(transaction=tx).to_dict() or {}
        if not family.get("mom_uid"):
            raise HTTPException(403, "Family unavailable.")
        mom = db.collection("users").document(family["mom_uid"])
        owner = mom.get(transaction=tx).to_dict() or {}
        if not authorized_link(family, user, owner):
            raise HTTPException(403, "Family sharing is unavailable.")
        items = current_tasks(family, owner, day_key=day_key, family_id=family_id)
        now = datetime.now(timezone.utc)
        affected_title = cleaned_title or ""
        event_kind = "new"
        emit_push = True

        if task_id is None:
            if user["role"] != "mom" or not cleaned_title:
                raise HTTPException(403, "Only Mom can assign tasks.")
            if len(items) >= 100:
                raise HTTPException(409, "Remove an old task before adding another.")
            effective_type = task_type if task_type in ("once", "daily") else "once"
            effective_due = None if effective_type == "daily" else normalize_due_date(due_date)
            new_id = uuid.uuid4().hex
            items.insert(
                0,
                {
                    "id": new_id,
                    "family_id": family_id,
                    "created_by": family["mom_uid"],
                    "assigned_to": family["dad_uid"],
                    "title": cleaned_title,
                    "notes": cleaned_notes or None,
                    "type": effective_type,
                    "due_date": effective_due,
                    "status": "PENDING",
                    "completed": False,
                    "completed_dates": [],
                    "reopened": False,
                    "assigned_at": now,
                    "created_at": now,
                    "updated_at": now,
                    "completed_at": None,
                },
            )
            event_id = new_id
        else:
            event_id = task_id
            item = next((entry for entry in items if entry["id"] == task_id), None)
            if not item:
                raise HTTPException(404, "Task not found.")
            affected_title = str(item.get("title") or "")
            current_status = str(item.get("status") or "PENDING").upper()

            if cancel and user["role"] == "mom":
                if current_status == "CANCELLED":
                    emit_push = False
                    event_kind = "cancelled"
                elif current_status == "COMPLETED":
                    raise HTTPException(409, "Completed tasks cannot be cancelled.")
                else:
                    item.update(
                        status="CANCELLED",
                        completed=False,
                        reopened=False,
                        completed_at=None,
                        updated_at=now,
                    )
                    event_kind = "cancelled"
            elif completed is not None and user["role"] == "dad":
                if current_status == "CANCELLED":
                    raise HTTPException(409, "Cancelled tasks cannot be completed.")
                if item.get("type") == "daily":
                    dates = set(item.get("completed_dates") or [])
                    was_done = day_key in dates
                    if completed:
                        dates.add(day_key)
                    else:
                        dates.discard(day_key)
                    if was_done == completed:
                        # Idempotent replay: do not change updated_at or emit duplicate push.
                        emit_push = False
                    else:
                        item.update(
                            completed=completed,
                            status="COMPLETED" if completed else "PENDING",
                            completed_dates=sorted(dates)[-MAX_COMPLETED_DATES:],
                            reopened=(not completed),
                            completed_at=(
                                max(now, item["assigned_at"])
                                if (completed and isinstance(item.get("assigned_at"), datetime))
                                else (now if completed else None)
                            ),
                            updated_at=now,
                        )
                else:
                    if bool(item.get("completed")) == completed:
                        # Idempotent replay: preserve original completed_at and do not emit duplicate push.
                        emit_push = False
                    else:
                        item.update(
                            completed=completed,
                            status="COMPLETED" if completed else "PENDING",
                            reopened=(not completed),
                            completed_at=(
                                max(now, item["assigned_at"])
                                if (completed and isinstance(item.get("assigned_at"), datetime))
                                else (now if completed else None)
                            ),
                            updated_at=now,
                        )
                event_kind = "completed" if completed else "reopened"
            elif user["role"] == "mom" and completed is None:
                if cleaned_title:
                    if current_status == "CANCELLED":
                        raise HTTPException(409, "Cancelled tasks cannot be edited.")
                    if current_status == "COMPLETED" and item.get("type") != "daily":
                        raise HTTPException(409, "Completed tasks cannot be edited.")
                    next_type = task_type if task_type in ("once", "daily") else item.get("type", "once")
                    if next_type == "daily":
                        next_due = None
                    elif due_date is not None:
                        next_due = normalize_due_date(due_date)
                    else:
                        next_due = item.get("due_date")
                    next_notes = (cleaned_notes or None) if notes is not None else item.get("notes")
                    type_changed = next_type != item.get("type", "once")
                    item.update(
                        title=cleaned_title,
                        notes=next_notes,
                        type=next_type,
                        due_date=next_due,
                        updated_at=now,
                        status="PENDING",
                        completed=False,
                        completed_at=None,
                        reopened=False,
                        completed_dates=[] if (type_changed or next_type == "once") else item.get("completed_dates", []),
                    )
                    event_kind = "updated"
                    affected_title = cleaned_title
                else:
                    items.remove(item)
                    event_kind = "deleted"
                    emit_push = False
            else:
                raise HTTPException(403, "This task change is unavailable.")
        tx.update(mom, {"family_tasks": {"link": family.get("link_id") or family["dad_uid"], "items": items}})
        return {"tasks": items}, event_kind, affected_title, event_id, emit_push

    result, event_kind, affected_title, event_id, emit_push = save(db.transaction())
    # Remote delivery is best-effort and must never roll back a committed task.
    if emit_push and event_kind in ("new", "updated", "cancelled", "completed", "reopened"):
        try:
            family = FamilyRepository.get_family(family_id) or {}
            recipient = family.get("dad_uid") if user["role"] == "mom" else family.get("mom_uid")
            if recipient:
                from app.services.fcm_sender import send_to_user

                push_title = {
                    "new": "You have a new family task.",
                    "updated": "A family task has been updated.",
                    "cancelled": "A family task has been cancelled.",
                    "completed": "Your partner completed a family task.",
                    "reopened": "A family task was reopened.",
                }[event_kind]
                push_body = "Tap to view."

                send_to_user(
                    recipient,
                    category="tasks",
                    title=push_title[:80],
                    body=push_body,
                    data={
                        "route": "tasks",
                        "event_id": f"task:{family_id}:{event_id}:{event_kind}",
                    },
                )
        except Exception as exc:
            logger.warning("Task notification failed (%s): %s", event_kind, type(exc).__name__)
    return result
