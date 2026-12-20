from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
from app.main import app
from app.repositories.reminder_repository import ReminderRepository
from app.repositories.appointment_repository import AppointmentRepository
from app.repositories.vitals_repository import VitalsRepository
from app.repositories.user_repository import UserRepository


def test_standalone_reminder_crud_is_mom_owned(monkeypatch):
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {"uid": token, "email_verified": True},
    )
    users = {
        "mom": {"uid": "mom", "role": "mom", "family_id": None},
        "dad": {"uid": "dad", "role": "dad", "family_id": None},
    }
    monkeypatch.setattr(UserRepository, "get_user", users.get)
    monkeypatch.setattr(VitalsRepository, "list_vitals", lambda uid, limit: {"vitals": []})
    monkeypatch.setattr(AppointmentRepository, "all", lambda uid: [])
    records = {}
    monkeypatch.setattr(ReminderRepository, "all", lambda uid: list(records.get(uid, {}).values()))
    def create(uid, data):
        bucket = records.setdefault(uid, {})
        if data["id"] in bucket:
            return bucket[data["id"]] == data
        bucket[data["id"]] = data
        return True
    monkeypatch.setattr(ReminderRepository, "create", create)
    monkeypatch.setattr(
        ReminderRepository,
        "update",
        lambda uid, data: data["id"] in records.get(uid, {}) and not records[uid].update({data["id"]: data}),
    )
    monkeypatch.setattr(
        ReminderRepository,
        "remove",
        lambda uid, reminder_id: records.get(uid, {}).pop(reminder_id, None),
    )
    api = TestClient(app)
    headers = lambda uid: {"Authorization": f"Bearer {uid}"}
    when = (datetime.now(timezone.utc) + timedelta(hours=2)).isoformat()
    payload = {"id": "rem_checkup", "title": "Take a rest", "note": "After lunch", "remind_at": when}

    assert api.post("/api/v1/reminders", headers=headers("dad"), json=payload).status_code == 403
    created = api.post("/api/v1/reminders", headers=headers("mom"), json=payload)
    assert created.status_code == 201
    assert created.json()["reminder"]["id"] == "rem_checkup"
    assert api.post("/api/v1/reminders", headers=headers("mom"), json=payload).status_code == 201
    assert api.post("/api/v1/reminders", headers=headers("mom"), json={**payload, "title": "Different"}).status_code == 409
    assert api.get("/api/v1/reminders", headers=headers("mom")).json()["reminders"][0]["id"] == "rem_checkup"
    dashboard = api.get("/api/v1/users/mom/dashboard", headers=headers("mom"))
    assert dashboard.status_code == 200
    assert dashboard.json()["reminders"][0]["id"] == "rem_checkup"

    update = {**payload, "title": "Rest and hydrate", "completed": True}
    assert api.patch("/api/v1/reminders/rem_checkup", headers=headers("mom"), json=update).status_code == 200
    assert api.get("/api/v1/reminders", headers=headers("mom")).json()["reminders"][0]["completed"] is True
    assert api.delete("/api/v1/reminders/rem_checkup", headers=headers("mom")).status_code == 200
    assert api.get("/api/v1/reminders", headers=headers("mom")).json()["reminders"] == []
