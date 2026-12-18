import uuid
from datetime import datetime, timezone

from fastapi import HTTPException
from google.cloud import firestore

from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.services.firebase import get_firestore_client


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
        if task_id is None:
            if user["role"] != "mom" or not title:
                raise HTTPException(403, "Only Mom can assign tasks.")
            if len(items) >= 100:
                raise HTTPException(409, "Remove an old task before adding another.")
            items.insert(0, {"id": uuid.uuid4().hex, "title": title, "completed": False, "updated_at": now})
        else:
            item = next((entry for entry in items if entry["id"] == task_id), None)
            if not item:
                raise HTTPException(404, "Task not found.")
            if completed is not None and user["role"] == "dad":
                if item["completed"] != completed:
                    item.update(completed=completed, updated_at=now)
            elif user["role"] == "mom" and completed is None:
                if title:
                    item.update(title=title, updated_at=now, completed=False)
                else:
                    items.remove(item)
            else:
                raise HTTPException(403, "This task change is unavailable.")
        tx.update(mom, {"family_tasks": {"link": family.get("link_id") or family["dad_uid"], "items": items}})
        return {"tasks": items}

    result = save(db.transaction())
    # Remote delivery is best-effort and must never roll back a committed task.
    try:
        family = FamilyRepository.get_family(user["family_id"]) or {}
        recipient = family.get("dad_uid") if user["role"] == "mom" else family.get("mom_uid")
        if recipient:
            from app.services.fcm_sender import send_to_user
            send_to_user(
                recipient,
                category="tasks",
                title="Family task update",
                body="A family task has been updated.",
                data={"route": "home", "event_id": f"task:{user['family_id']}:{task_id or 'new'}"},
            )
    except Exception:
        pass
    return result
