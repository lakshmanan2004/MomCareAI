from datetime import datetime, timezone
from hashlib import sha256

from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository


def notifications(user, tasks, visits):
    profile = UserRepository.get_user(user["uid"]) or {}
    preferences = profile.get("notification_preferences") or {}
    state = profile.get("notification_state") or {}
    items = []
    now = datetime.now(timezone.utc)

    def add(kind, source, updated, title):
        key = sha256(f"{kind}:{source}:{updated}".encode()).hexdigest()
        if state.get(key) != "dismissed":
            items.append({"id": key, "kind": kind, "target": source, "title": title,
                          "time": updated, "read": state.get(key) == "read"})

    if preferences.get("family", True):
        if user["role"] == "dad" and not user.get("family_id") and user.get("email_verified") and user.get("email"):
            invite = FamilyRepository.get_pending_invitation_by_email(user["email"])
            if invite:
                add("invitation", invite["invitation_id"], invite["created_at"], "")
        for task in tasks:
            status = str(task.get("status") or "").upper()
            if user["role"] == "mom":
                if status == "COMPLETED" or task.get("completed"):
                    add("completed", task["id"], task["updated_at"], task["title"])
                elif task.get("reopened") and status != "CANCELLED":
                    add("reopened", task["id"], task["updated_at"], task["title"])
            else:
                if status == "CANCELLED":
                    add("cancelled", task["id"], task["updated_at"], task["title"])
                elif not task.get("completed"):
                    add("task", task["id"], task["updated_at"], task["title"])
    if preferences.get("appointments", True) and user["role"] == "mom":
        for visit in visits:
            if visit.get("remind_at") and visit["remind_at"] <= now <= visit["date_time"]:
                add("appointment", visit["id"], visit["remind_at"], visit["doctor_name"])
    items.sort(key=lambda item: item["time"], reverse=True)
    return {"notifications": items, "preferences": preferences}
