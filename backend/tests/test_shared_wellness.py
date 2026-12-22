from fastapi import FastAPI
from fastapi.testclient import TestClient

from app.api.v1.endpoints import care
from app.core import security


def _make_client(user: dict, monkeypatch) -> TestClient:
    app = FastAPI()
    app.include_router(care.router, prefix="/api/v1")
    app.dependency_overrides[security.get_current_user] = lambda: user
    monkeypatch.setattr(
        security.UserRepository,
        "get_user",
        staticmethod(lambda uid: {**user, "uid": uid, "deletion_status": "active"}),
    )
    return TestClient(app)


class _FakeSnap:
    def __init__(self, payload: dict):
        self._payload = payload

    def to_dict(self):
        return self._payload


class _FakeDoc:
    def __init__(self, data: dict):
        self._data = data

    def collection(self, name: str):
        return _FakeCol(self._data.get(name, {}))

    def get(self):
        return _FakeSnap(self._data)


class _FakeCol:
    def __init__(self, docs: dict):
        self._docs = docs

    def document(self, doc_id: str):
        return _FakeDoc(self._docs.get(doc_id, {}))


class _FakeDb:
    def __init__(self, tree: dict):
        self._tree = tree

    def collection(self, name: str):
        return _FakeCol(self._tree.get(name, {}))


def test_shared_wellness_unlinked_dad_returns_empty(monkeypatch):
    client = _make_client({"uid": "dad-1", "role": "dad", "family_id": None}, monkeypatch)
    resp = client.get("/api/v1/care/shared")
    assert resp.status_code == 200
    body = resp.json()
    assert body["has_family"] is False
    assert body["mood_entries"] is None
    assert body["kick_sessions"] is None
    assert body["nutrition"] is None


def test_shared_wellness_respects_permissions_and_hides_private_fields(monkeypatch):
    sample_wellness = {
        "data": {
            "moodEntries": [
                {"id": "m1", "label": "Calm", "recordedAt": "2026-12-20T10:00:00Z"},
                {"id": "m2", "label": "Happy", "recordedAt": "2026-12-21T10:00:00Z"},
            ],
            "kickSessions": [
                {
                    "id": "k1",
                    "startedAt": "2026-12-21T08:00:00Z",
                    "endedAt": "2026-12-21T08:30:00Z",
                    "kickTimestamps": [
                        "2026-12-21T08:05:00Z",
                        "2026-12-21T08:15:00Z",
                    ],
                }
            ],
            "mealEntries": [
                {"id": "meal1", "title": "Oats", "mealTime": "2026-12-21T07:00:00Z"}
            ],
            "waterEntries": [
                {"id": "w1", "glasses": 2, "recordedAt": "2026-12-21T07:30:00Z"}
            ],
            "waterTarget": 8,
            "doctorQuestions": [{"id": "q1", "question": "Private question"}],
            "exerciseSessions": [{"id": "e1", "activityName": "Yoga"}],
        }
    }
    fake_db = _FakeDb({"users": {"mom-1": {"care": {"wellness": sample_wellness}}}})

    monkeypatch.setattr(care, "get_firestore_client", lambda: fake_db)
    monkeypatch.setattr(
        care.FamilyRepository,
        "get_family",
        staticmethod(
            lambda fid: {
                "family_id": fid,
                "mom_uid": "mom-1",
                "dad_uid": "dad-1",
                "mom_account_status": "active",
                "dad_account_status": "active",
            }
        ),
    )
    monkeypatch.setattr(
        care.SharingRepository,
        "get_permissions",
        staticmethod(
            lambda fid: {
                "mood_updates": True,
                "kick_count": True,
                "nutrition_updates": False,
            }
        ),
    )

    client = _make_client({"uid": "dad-1", "role": "dad", "family_id": "fam-1"}, monkeypatch)
    resp = client.get("/api/v1/care/shared")
    assert resp.status_code == 200
    body = resp.json()
    assert resp.headers.get("cache-control") == "no-store"
    assert body["has_family"] is True
    assert [m["id"] for m in body["mood_entries"]] == ["m2", "m1"]
    assert body["kick_sessions"][0]["kickCount"] == 2
    assert body["nutrition"] is None
    assert "doctorQuestions" not in body
    assert "exerciseSessions" not in body
    assert "mom_uid" not in body


def test_shared_wellness_all_off_returns_null_sections(monkeypatch):
    monkeypatch.setattr(
        care.FamilyRepository,
        "get_family",
        staticmethod(
            lambda fid: {
                "family_id": fid,
                "mom_uid": "mom-1",
                "dad_uid": "dad-1",
                "mom_account_status": "active",
                "dad_account_status": "active",
            }
        ),
    )
    monkeypatch.setattr(
        care.SharingRepository,
        "get_permissions",
        staticmethod(lambda fid: {}),
    )
    client = _make_client({"uid": "dad-1", "role": "dad", "family_id": "fam-1"}, monkeypatch)
    resp = client.get("/api/v1/care/shared")
    assert resp.status_code == 200
    body = resp.json()
    assert body["mood_entries"] is None
    assert body["kick_sessions"] is None
    assert body["nutrition"] is None


def test_shared_wellness_rejects_mom_role(monkeypatch):
    client = _make_client({"uid": "mom-1", "role": "mom", "family_id": "fam-1"}, monkeypatch)
    resp = client.get("/api/v1/care/shared")
    assert resp.status_code == 403
