from datetime import datetime, timezone

from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository


class _FakeSnapshot:
    def __init__(self, data):
        self._data = data

    def to_dict(self):
        return self._data


class _FakeDocRef:
    def __init__(self, store, key):
        self._store = store
        self._key = key

    def get(self, transaction=None):
        return _FakeSnapshot(self._store.get(self._key))


class _FakeCollection:
    def __init__(self, store, name):
        self._store = store
        self._name = name

    def document(self, doc_id):
        return _FakeDocRef(self._store, (self._name, doc_id))


class _FakeTx:
    def __init__(self, store):
        self._store = store
        self._max_attempts = 1
        self._read_only = False
        self._id = "fake-tx"

    def _begin(self, retry_id=None):
        pass

    def _commit(self):
        pass

    def _rollback(self):
        pass

    def _clean_up(self):
        pass

    def update(self, ref, payload):
        existing = dict(self._store.get(ref._key) or {})
        existing.update(payload)
        self._store[ref._key] = existing


class _FakeFirestore:
    def __init__(self, store):
        self._store = store

    def collection(self, name):
        return _FakeCollection(self._store, name)

    def transaction(self):
        return _FakeTx(self._store)


@pytest.fixture
def env(monkeypatch):
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {"uid": token, "email_verified": True},
    )

    store = {
        ("families", "family-1"): {
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "link_id": "link-1",
            "status": "active",
            "mom_account_status": "active",
            "dad_account_status": "active",
        },
        ("users", "mom-1"): {
            "uid": "mom-1",
            "role": "mom",
            "family_id": "family-1",
            "deletion_status": "active",
            "privacy_preferences": {"family_sharing": True},
        },
        ("users", "dad-1"): {
            "uid": "dad-1",
            "role": "dad",
            "family_id": "family-1",
            "deletion_status": "active",
        },
        ("users", "outside-1"): {
            "uid": "outside-1",
            "role": "mom",
            "family_id": None,
            "deletion_status": "active",
        },
    }

    sent_pushes = []
    fail_push = {"flag": False}

    def fake_send(recipient, *, category, title, body, data):
        if fail_push["flag"]:
            raise RuntimeError("FCM unavailable")
        sent_pushes.append(
            {
                "recipient": recipient,
                "category": category,
                "title": title,
                "body": body,
                "data": data,
            }
        )
        return {"sent": 1}

    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: store.get(("users", uid)),
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda fid: store.get(("families", fid)),
    )
    monkeypatch.setattr(
        "app.services.family_tasks.get_firestore_client",
        lambda: _FakeFirestore(store),
    )
    monkeypatch.setattr("app.services.fcm_sender.send_to_user", fake_send)

    client = TestClient(app)

    def req(uid, method, path, body=None):
        return client.request(
            method,
            f"/api/v1/{path}",
            headers={"Authorization": f"Bearer {uid}"},
            json=body,
        )

    return req, store, sent_pushes, fail_push


def test_ft_lifecycle_validation_and_notifications(env):
    req, store, pushes, fail_push = env

    # FT-02 / FT-03: Empty & whitespace-only rejected
    assert req("mom-1", "POST", "tasks", {"title": ""}).status_code == 422
    assert req("mom-1", "POST", "tasks", {"title": "   "}).status_code == 422

    # FT-06: Invalid due date rejected
    assert req("mom-1", "POST", "tasks", {"title": "Buy milk", "due_date": "not-a-date"}).status_code == 400

    # FT-01 / FT-04 / FT-05 / FT-23: Create valid task without due date or notes
    res = req("mom-1", "POST", "tasks", {"title": "Buy groceries"})
    assert res.status_code == 201
    task = res.json()["tasks"][0]
    tid = task["id"]
    assert task["status"] == "PENDING"
    assert task["family_id"] == "family-1"
    assert task["created_by"] == "mom-1"
    assert task["assigned_to"] == "dad-1"
    assert task["due_date"] is None
    assert task["notes"] is None
    assert pushes[-1]["recipient"] == "dad-1"
    assert pushes[-1]["title"] == "You have a new family task."

    # FT-09: Dad views assigned task
    dad_tasks = req("dad-1", "GET", "tasks").json()["tasks"]
    assert len(dad_tasks) == 1 and dad_tasks[0]["id"] == tid

    # FT-15: Dad cannot edit Mom's task title/notes/due_date
    assert req("dad-1", "PATCH", f"tasks/{tid}", {"title": "Hacked"}).status_code == 403

    # FT-16: Unrelated user cannot access or create family tasks
    assert req("outside-1", "GET", "tasks").json()["tasks"] == []
    assert req("outside-1", "POST", "tasks", {"title": "Nope"}).status_code == 403

    # FT-10: Mom edits pending task with notes and due date
    upd = req(
        "mom-1",
        "PATCH",
        f"tasks/{tid}",
        {"title": "Buy fresh groceries", "notes": "Milk and fruit", "due_date": "2026-12-30"},
    )
    assert upd.status_code == 200
    edited = upd.json()["tasks"][0]
    assert edited["title"] == "Buy fresh groceries"
    assert edited["notes"] == "Milk and fruit"
    assert edited["due_date"] == "2026-12-30"
    assert pushes[-1]["title"] == "A family task has been updated."

    # FT-12 / FT-24: Dad completes task -> Mom notified
    comp = req("dad-1", "PATCH", f"tasks/{tid}/completion", {"completed": True})
    assert comp.status_code == 200
    done = comp.json()["tasks"][0]
    assert done["status"] == "COMPLETED"
    assert done["completed"] is True
    assert done["completed_at"] is not None
    assert pushes[-1]["recipient"] == "mom-1"
    assert pushes[-1]["title"] == "Your partner completed a family task."

    # FT-13: Duplicate completion is idempotent -> no duplicate push
    push_count = len(pushes)
    dup = req("dad-1", "PATCH", f"tasks/{tid}/completion", {"completed": True})
    assert dup.status_code == 200
    assert len(pushes) == push_count

    # FT-11 / FT-14: Create & cancel a second task; Dad cannot complete cancelled task
    res2 = req("mom-1", "POST", "tasks", {"title": "Pick up report"})
    tid2 = res2.json()["tasks"][0]["id"]
    cancel_res = req("mom-1", "POST", f"tasks/{tid2}/cancel")
    assert cancel_res.status_code == 200
    cancelled = next(t for t in cancel_res.json()["tasks"] if t["id"] == tid2)
    assert cancelled["status"] == "CANCELLED"
    assert pushes[-1]["recipient"] == "dad-1"
    assert pushes[-1]["title"] == "A family task has been cancelled."
    assert req("dad-1", "PATCH", f"tasks/{tid2}/completion", {"completed": True}).status_code == 409

    # FT-26: Notification failure does not roll back saved task
    fail_push["flag"] = True
    res3 = req("mom-1", "POST", "tasks", {"title": "Prepare hospital bag"})
    assert res3.status_code == 201
    assert any(t["title"] == "Prepare hospital bag" for t in res3.json()["tasks"])

    # FT-17: Unlinking immediately revokes Dad's access
    store[("families", "family-1")]["status"] = "unlinked"
    assert req("dad-1", "GET", "tasks").json()["tasks"] == []
    assert req("dad-1", "PATCH", f"tasks/{tid}/completion", {"completed": False}).status_code == 403


def test_ft_assigned_and_finished_dates_rules(env):
    req, store, _, _ = env

    # FT-36 / FT-37: Task created -> assigned_at recorded, completed_at remains None
    res = req("mom-1", "POST", "tasks", {"title": "Collect report", "due_date": "2026-12-20"})
    assert res.status_code == 201
    created = res.json()["tasks"][0]
    tid = created["id"]
    assigned_at = created["assigned_at"]
    assert assigned_at is not None
    assert created["completed_at"] is None

    # FT-42: Client attempts timestamp modification -> rejected (422)
    assert req(
        "mom-1",
        "POST",
        "tasks",
        {"title": "Forged", "assigned_at": "2020-01-01T00:00:00Z"},
    ).status_code == 422
    assert req(
        "mom-1",
        "PATCH",
        f"tasks/{tid}",
        {"title": "Forged", "completed_at": "2020-01-01T00:00:00Z"},
    ).status_code == 422
    assert req(
        "dad-1",
        "PATCH",
        f"tasks/{tid}/completion",
        {"completed": True, "completed_at": "2020-01-01T00:00:00Z"},
    ).status_code == 422

    # FT-39: Mom edits task -> original assigned_at preserved
    upd = req("mom-1", "PATCH", f"tasks/{tid}", {"title": "Collect lab report"})
    assert upd.status_code == 200
    assert upd.json()["tasks"][0]["assigned_at"] == assigned_at
    assert upd.json()["tasks"][0]["completed_at"] is None

    # FT-38 / FT-46 / FT-47: Dad completes task (after due date) -> finished date auto recorded, same for Mom & Dad
    comp = req("dad-1", "PATCH", f"tasks/{tid}/completion", {"completed": True})
    assert comp.status_code == 200
    done = comp.json()["tasks"][0]
    finished_at = done["completed_at"]
    assert finished_at is not None
    assert finished_at >= assigned_at
    mom_view = req("mom-1", "GET", "tasks").json()["tasks"][0]
    dad_view = req("dad-1", "GET", "tasks").json()["tasks"][0]
    assert mom_view["assigned_at"] == dad_view["assigned_at"] == assigned_at
    assert mom_view["completed_at"] == dad_view["completed_at"] == finished_at

    # FT-40: Duplicate completion request preserves original completed_at
    dup = req("dad-1", "PATCH", f"tasks/{tid}/completion", {"completed": True})
    assert dup.status_code == 200
    assert dup.json()["tasks"][0]["completed_at"] == finished_at

    # FT-41: Cancelled task has no completed_at
    res2 = req("mom-1", "POST", "tasks", {"title": "Optional errand"})
    tid2 = res2.json()["tasks"][0]["id"]
    cancelled = req("mom-1", "POST", f"tasks/{tid2}/cancel").json()["tasks"]
    c_task = next(t for t in cancelled if t["id"] == tid2)
    assert c_task["status"] == "CANCELLED"
    assert c_task["completed_at"] is None

    # FT-45: Legacy task without historical timestamps does NOT fabricate assigned_at/completed_at
    store[("users", "mom-1")]["family_tasks"]["items"].append(
        {"id": "legacy-1", "title": "Old task", "completed": True, "updated_at": datetime.now(timezone.utc)}
    )
    legacy = next(t for t in req("mom-1", "GET", "tasks").json()["tasks"] if t["id"] == "legacy-1")
    assert legacy["assigned_at"] is None
    assert legacy["completed_at"] is None
