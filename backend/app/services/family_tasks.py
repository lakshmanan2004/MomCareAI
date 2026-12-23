import logging
import uuid
from datetime import datetime, timezone

from fastapi import HTTPException
from google.cloud import firestore

from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.services.firebase import get_firestore_client

logger = logging.getLogger(__name__)


def authorized_link(family, user, owner):
    role = user["role"]
    return (family.get("mom_uid") and family.get("dad_uid") and
            family.get(f"{role}_uid") == user["uid"] and family.get("status") == "active" and
            family.get("owner_uid", family["mom_uid"]) == family["mom_uid"] and
            family.get("mom_account_status", "active") == family.get("dad_account_status", "active") == "active" and
            owner.get("role") == "mom" and owner.get("deletion_status", "active") == "active" and
            (owner.get("privacy_preferences") or {}).get("family_sharing") is not False)


def current_tasks(family, owner):
    record = owner.get("family_tasks") or {}
    if record.get("link") != (family.get("link_id") or family.get("dad_uid")):
        return []
    return record.get("items", [])


def list_tasks(user):
    if not user.get("family_id"):
        return []
    family = FamilyRepository.get_family(user["family_id"]) or {}
    if not family.get("mom_uid") or not family.get("dad_uid"):
        return []
    owner = UserRepository.get_user(family["mom_uid"]) or {}
    if not authorized_link(family, user, owner):
        return []
    return current_tasks(family, owner)


def change_task(user, *, title=None, task_id=None, completed=None):
    if not user.get("family_id"):
        raise HTTPException(403, "Link a family to share tasks.")
    db = get_firestore_client()
    ref = db.collection("families").document(user["family_id"])

    @firestore.transactional
    def save(tx):
        family = ref.get(transaction=tx).to_dict() or {}
        if not family.get("mom_uid"):
            raise HTTPException(403, "Family unavailable.")
        mom = db.collection("users").document(family["mom_uid"])
        owner = mom.get(transaction=tx).to_dict() or {}
        if not authorized_link(family, user, owner):
            raise HTTPException(403, "Family sharing is unavailable.")
        items = current_tasks(family, owner)
        now = datetime.now(timezone.utc)
        affected_title = title or ""
        event_kind = "new"
        if task_id is None:
            if user["role"] != "mom" or not title:
                raise HTTPException(403, "Only Mom can assign tasks.")
            if len(items) >= 100:
                raise HTTPException(409, "Remove an old task before adding another.")
            new_id = uuid.uuid4().hex
            items.insert(0, {"id": new_id, "title": title, "completed": False, "updated_at": now})
            event_id = new_id
        else:
            event_id = task_id
            item = next((entry for entry in items if entry["id"] == task_id), None)
            if not item:
                raise HTTPException(404, "Task not found.")
            affected_title = str(item.get("title") or "")
            if completed is not None and user["role"] == "dad":
                if item["completed"] != completed:
                    item.update(completed=completed, updated_at=now)
                event_kind = "completed" if completed else "reopened"
            elif user["role"] == "mom" and completed is None:
                if title:
                    item.update(title=title, updated_at=now, completed=False)
                    event_kind = "updated"
                    affected_title = title
                else:
                    items.remove(item)
                    event_kind = "deleted"
            else:
                raise HTTPException(403, "This task change is unavailable.")
        tx.update(mom, {"family_tasks": {"link": family.get("link_id") or family["dad_uid"], "items": items}})
        return {"tasks": items}, event_kind, affected_title, event_id

    result, event_kind, affected_title, event_id = save(db.transaction())
    # Remote delivery is best-effort and must never roll back a committed task.
    if event_kind != "deleted":
        try:
            family = FamilyRepository.get_family(user["family_id"]) or {}
            recipient = family.get("dad_uid") if user["role"] == "mom" else family.get("mom_uid")
            if recipient:
                from app.services.fcm_sender import send_to_user

                clean_title = " ".join(affected_title.split())
                if event_kind == "new":
                    push_title = "📝 New task from Mom"
                    push_body = clean_title or "Mom assigned a new family task for you."
                elif event_kind == "completed":
                    push_title = "✅ Task completed by Dad"
                    push_body = (
                        f'"{clean_title}" is done!'
                        if clean_title
                        else "Dad marked a family task as completed."
                    )
                elif event_kind == "reopened":
                    push_title = "↩️ Task reopened by Dad"
                    push_body = (
                        f'"{clean_title}" was marked pending again.'
                        if clean_title
                        else "Dad reopened a family task."
                    )
                else:
                    push_title = "✏️ Task updated by Mom"
                    push_body = clean_title or "Mom updated a family task."

                if len(push_body) > 160:
                    push_body = push_body[:157] + "..."

                send_to_user(
                    recipient,
                    category="tasks",
                    title=push_title[:80],
                    body=push_body,
                    data={
                        "route": "tasks",
                        "event_id": f"task:{user['family_id']}:{event_id}:{event_kind}",
                    },
                )
        except Exception as exc:
            logger.warning("Task notification failed (%s): %s", event_kind, type(exc).__name__)
    return result
