from datetime import datetime, timedelta, timezone

from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.appointment_repository import AppointmentRepository
from app.repositories.family_repository import FamilyRepository
from app.repositories.pregnancy_repository import PregnancyRepository
from app.repositories.sharing_repository import SharingRepository
from app.repositories.user_repository import UserRepository
from app.repositories.vitals_repository import VitalsRepository
from app.repositories.reminder_repository import ReminderRepository


@pytest.fixture
def setup(monkeypatch):
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.auth.verify_id_token",
                        lambda token, **_kwargs: {"uid": token, "email_verified": True})
    users = {uid: {"uid": uid, "role": "dad" if uid == "dad" else "mom",
                   "family_id": None if uid == "outside" else "family"}
             for uid in ("mom", "dad", "outside")}
    monkeypatch.setattr(UserRepository, "get_user", users.get)
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: {
        "mom_uid": "mom", "dad_uid": "dad", "status": "active"})
    permissions = {"appointments": False}
    monkeypatch.setattr(SharingRepository, "get_permissions", lambda fid: permissions)
    monkeypatch.setattr(PregnancyRepository, "get_profile", lambda fid: None)
    monkeypatch.setattr(ReminderRepository, "all", lambda uid: [])
    monkeypatch.setattr(VitalsRepository, "list_vitals", lambda uid, limit: {"vitals": []})
    records = {}
    monkeypatch.setattr(AppointmentRepository, "all",
                        lambda uid: [data for (owner, _), data in records.items() if uid == owner])
    def create(uid, data):
        return records.setdefault((uid, data["id"]), data) == data
    def update(uid, data):
        key = (uid, data["id"])
        if key not in records:
            return False
        records[key] = data
        return True
    monkeypatch.setattr(AppointmentRepository, "create", create)
    monkeypatch.setattr(AppointmentRepository, "update", update)
    monkeypatch.setattr(AppointmentRepository, "remove", lambda uid, key: records.pop((uid, key), None))
    api = TestClient(app)
    def request(uid, method="GET", path="appointments", body=None):
        return api.request(method, "/api/v1/" + path, headers={"Authorization": "Bearer " + uid}, json=body)
    return request, permissions


def test_dashboard_appointment_lifecycle(setup):
    request, permissions = setup
    start = datetime.now(timezone.utc) + timedelta(days=5)
    data = dict(id="appt_123", doctor_name="Test", hospital_name="Clinic", type="regularCheckup",
                date_time=start.isoformat(), notes="Private", reminder="hour1")
    assert request("dad", "POST", body=data).status_code == 403
    assert request("mom", "POST", body={**data, "owner_uid": "outside"}).status_code == 422
    assert request("mom", "POST", body={**data, "date_time": "2026-01-01T10:00:00"}).status_code == 422
    for _ in range(2):
        assert request("mom", "POST", body=data).status_code == 201
    assert len(request("mom").json()["appointments"]) == 1
    assert request("outside").json()["appointments"] == []
    assert request("outside", "PATCH", "appointments/appt_123", data).status_code == 404
    assert not request("dad").json()["appointments"]
    assert request("dad", path="users/mom/dashboard").status_code == 403
    permissions["appointments"] = True
    shared = request("dad", path="users/dad/dashboard").json()
    assert shared["next_appointment"]["doctor_name"] == "Test"
    assert "notes" not in shared["next_appointment"] and not shared["reminders"]
    permissions["appointments"] = False
    assert request("dad", path="users/dad/dashboard").json()["next_appointment"] is None
    reminder = request("mom", path="reminders").json()["reminders"][0]
    assert datetime.fromisoformat(reminder["remind_at"].replace("Z", "+00:00")) == start - timedelta(hours=1)
    assert request("mom", "PATCH", "appointments/appt_123", {**data, "status": "cancelled"}).is_success
    assert not request("mom", path="reminders").json()["reminders"]
    assert request("mom", path="users/mom/dashboard").json()["next_appointment"] is None
    assert request("mom", "DELETE", "appointments/appt_123").is_success
    assert not request("mom").json()["appointments"]


def test_task_and_inbox_bound_to_current_link(setup, monkeypatch):
    request, _ = setup
    family = FamilyRepository.get_family("family")
    owner = {"uid": "mom", "role": "mom", "family_id": "family",
             "family_tasks": {"link": "current", "items": [
                 {"id": "first", "completed": False, "updated_at": datetime.now(timezone.utc), "title": "Test"}
             ]}}
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: family)
    original = UserRepository.get_user
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: owner if uid == "mom" else original(uid))
    assert not request("dad", path="tasks").json()["tasks"]
    family["link_id"] = "current"
    assert request("dad", path="tasks").json()["tasks"][0]["title"] == "Test"
    assert request("dad", path="notifications").json()["notifications"][0]["kind"] == "task"
    assert request("dad", "POST", "tasks", {"title": "denied"}).status_code == 403
    assert request("dad", "PATCH", "notifications", {"ids": ["forged"], "state": "read"}).status_code == 404
    owner["privacy_preferences"] = {"family_sharing": False}
    assert not request("dad", path="tasks").json()["tasks"]
    assert not request("dad", path="notifications").json()["notifications"]


def test_daily_task_resets_across_days_and_once_preserves_due_date(setup, monkeypatch):
    request, _ = setup
    family = {**FamilyRepository.get_family("family"), "link_id": "current"}
    owner = {
        "uid": "mom",
        "role": "mom",
        "family_id": "family",
        "family_tasks": {
            "link": "current",
            "items": [
                {
                    "id": "daily-1",
                    "title": "Refill water bottle",
                    "type": "daily",
                    "completed": True,
                    "completed_dates": ["2026-12-26"],
                    "updated_at": datetime.now(timezone.utc),
                },
                {
                    "id": "once-1",
                    "title": "Pick up lab report",
                    "type": "once",
                    "due_date": "2026-12-30",
                    "completed": False,
                    "updated_at": datetime.now(timezone.utc),
                },
            ],
        },
    }
    monkeypatch.setattr(FamilyRepository, "get_family", lambda fid: family)
    original = UserRepository.get_user
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: owner if uid == "mom" else original(uid))

    yesterday = request("dad", path="tasks?date=2026-12-26").json()["tasks"]
    daily_yesterday = next(t for t in yesterday if t["id"] == "daily-1")
    once_yesterday = next(t for t in yesterday if t["id"] == "once-1")
    assert daily_yesterday["completed"] is True
    assert once_yesterday["due_date"] == "2026-12-30"
    assert once_yesterday["completed"] is False

    today = request("dad", path="tasks?date=2026-12-27").json()["tasks"]
    daily_today = next(t for t in today if t["id"] == "daily-1")
    assert daily_today["type"] == "daily"
    assert daily_today["completed"] is False
    assert daily_today["due_date"] is None
