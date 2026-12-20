from datetime import date, datetime, timedelta, timezone
from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.user_repository import UserRepository
from tests.test_health_records_and_vitals import _FakeFirestoreClient


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    yield TestClient(app)


@pytest.fixture
def fake_db(monkeypatch):
    db = _FakeFirestoreClient()
    monkeypatch.setattr(
        "app.repositories.health_record_repository.get_firestore_client",
        lambda: db,
    )
    monkeypatch.setattr(
        "app.repositories.vitals_repository.get_firestore_client",
        lambda: db,
    )
    monkeypatch.setattr(
        "app.repositories.family_repository.get_firestore_client",
        lambda: db,
    )
    return db


def _mock_users_and_tokens(monkeypatch, users_by_uid: dict[str, dict]):
    def verify_token(token: str, **_kwargs):
        if token not in users_by_uid:
            raise Exception("Invalid token")
        return {
            "uid": token,
            "email": f"{token}@example.com",
            "email_verified": True,
        }

    monkeypatch.setattr("app.core.security.auth.verify_id_token", verify_token)
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: users_by_uid.get(uid),
    )


def test_unauthenticated_and_dad_access_denied(client, fake_db, monkeypatch):
    # Unauthenticated -> 401
    assert client.get("/api/v1/health-records").status_code == 401
    assert client.post("/api/v1/health-records", json={}).status_code == 401
    assert client.get("/api/v1/vitals").status_code == 401
    assert client.post("/api/v1/vitals", json={}).status_code == 401

    _mock_users_and_tokens(
        monkeypatch,
        {
            "dad-1": {
                "uid": "dad-1",
                "role": "dad",
                "family_id": "fam-1",
                "deletion_status": "active",
            },
            "deleted-mom": {
                "uid": "deleted-mom",
                "role": "mom",
                "deletion_status": "pending",
            },
        },
    )

    dad_headers = {"Authorization": "Bearer dad-1"}
    assert client.get("/api/v1/health-records", headers=dad_headers).status_code == 404
    assert (
        client.post(
            "/api/v1/health-records",
            headers=dad_headers,
            json={
                "title": "Scan",
                "category": "lab_reports",
                "record_date": "2026-12-01",
            },
        ).status_code
        == 403
    )
    assert client.get("/api/v1/health-records/rec-1", headers=dad_headers).status_code == 404
    assert (
        client.patch(
            "/api/v1/health-records/rec-1",
            headers=dad_headers,
            json={"title": "Updated"},
        ).status_code
        == 403
    )
    assert client.delete("/api/v1/health-records/rec-1", headers=dad_headers).status_code == 403

    assert client.get("/api/v1/vitals", headers=dad_headers).status_code == 403
    assert (
        client.post(
            "/api/v1/vitals",
            headers=dad_headers,
            json={
                "vital_type": "weight",
                "numeric_value": 62.0,
                "unit": "kg",
                "recorded_at": datetime.now(timezone.utc).isoformat(),
            },
        ).status_code
        == 403
    )
    assert client.get("/api/v1/vitals/vit-1", headers=dad_headers).status_code == 403
    assert (
        client.patch(
            "/api/v1/vitals/vit-1",
            headers=dad_headers,
            json={"numeric_value": 63.0},
        ).status_code
        == 403
    )
    assert client.delete("/api/v1/vitals/vit-1", headers=dad_headers).status_code == 403

    # Pending deletion Mom -> 403
    assert (
        client.get(
            "/api/v1/health-records",
            headers={"Authorization": "Bearer deleted-mom"},
        ).status_code
        == 403
    )


def test_health_records_crud_pagination_filters_and_isolation(
    client, fake_db, monkeypatch
):
    _mock_users_and_tokens(
        monkeypatch,
        {
            "mom-a": {
                "uid": "mom-a",
                "role": "mom",
                "family_id": None,
                "deletion_status": "active",
            },
            "mom-b": {
                "uid": "mom-b",
                "role": "mom",
                "family_id": "fam-b",
                "deletion_status": "active",
            },
        },
    )
    mom_a = {"Authorization": "Bearer mom-a"}
    mom_b = {"Authorization": "Bearer mom-b"}

    # Mom without family_id creates 3 records
    r1 = client.post(
        "/api/v1/health-records",
        headers=mom_a,
        json={
            "title": "Week 12 Ultrasound",
            "category": "ultrasound_scan_reports",
            "record_date": "2026-10-10",
            "doctor_or_hospital": "City Care",
        },
    )
    assert r1.status_code == 201
    rec1_id = r1.json()["record"]["record_id"]
    assert r1.json()["record"]["owner_uid"] == "mom-a"
    assert r1.json()["record"]["family_id"] is None

    r2 = client.post(
        "/api/v1/health-records",
        headers=mom_a,
        json={
            "title": "Iron Supplements",
            "category": "prescriptions",
            "record_date": "2026-11-15",
        },
    )
    assert r2.status_code == 201
    rec2_id = r2.json()["record"]["record_id"]

    r3 = client.post(
        "/api/v1/health-records",
        headers=mom_a,
        json={
            "title": "CBC Lab Report",
            "category": "lab_reports",
            "record_date": "2026-12-01",
        },
    )
    assert r3.status_code == 201
    rec3_id = r3.json()["record"]["record_id"]

    # Cross-user access denied
    assert client.get(f"/api/v1/health-records/{rec1_id}", headers=mom_b).status_code == 403
    assert (
        client.patch(
            f"/api/v1/health-records/{rec1_id}",
            headers=mom_b,
            json={"title": "Hacked"},
        ).status_code
        == 403
    )
    assert client.delete(f"/api/v1/health-records/{rec1_id}", headers=mom_b).status_code == 403

    # Pagination
    page1 = client.get("/api/v1/health-records?limit=2", headers=mom_a)
    assert page1.status_code == 200
    body1 = page1.json()
    assert body1["total_count"] == 3
    assert body1["has_more"] is True
    assert [r["record_id"] for r in body1["records"]] == [rec3_id, rec2_id]

    page2 = client.get(
        f"/api/v1/health-records?limit=2&cursor={body1['next_cursor']}",
        headers=mom_a,
    )
    assert page2.status_code == 200
    assert page2.json()["has_more"] is False
    assert [r["record_id"] for r in page2.json()["records"]] == [rec1_id]

    # Category + date filter
    filtered = client.get(
        "/api/v1/health-records?category=prescriptions&start_date=2026-11-01&end_date=2026-11-30",
        headers=mom_a,
    )
    assert filtered.status_code == 200
    assert filtered.json()["total_count"] == 1
    assert filtered.json()["records"][0]["record_id"] == rec2_id

    # Update
    updated = client.patch(
        f"/api/v1/health-records/{rec2_id}",
        headers=mom_a,
        json={"description": "Take after lunch"},
    )
    assert updated.status_code == 200
    assert updated.json()["record"]["description"] == "Take after lunch"

    # Soft delete hides from get/list/patch/delete
    deleted = client.delete(f"/api/v1/health-records/{rec2_id}", headers=mom_a)
    assert deleted.status_code == 200
    assert deleted.json()["record"]["is_deleted"] is True
    assert client.get(f"/api/v1/health-records/{rec2_id}", headers=mom_a).status_code == 404
    assert client.delete(f"/api/v1/health-records/{rec2_id}", headers=mom_a).status_code == 404
    after_delete = client.get("/api/v1/health-records", headers=mom_a)
    assert after_delete.json()["total_count"] == 2

    # Invalid IDs and validation errors
    assert client.get("/api/v1/health-records/bad..id", headers=mom_a).status_code == 400
    assert client.get("/api/v1/health-records/%20%20", headers=mom_a).status_code == 400
    assert (
        client.get(
            "/api/v1/health-records?start_date=2026-12-10&end_date=2026-12-01",
            headers=mom_a,
        ).status_code
        == 400
    )
    assert (
        client.post(
            "/api/v1/health-records",
            headers=mom_a,
            json={
                "owner_uid": "mom-b",
                "title": "Spoofed",
                "category": "lab_reports",
                "record_date": "2026-12-01",
            },
        ).status_code
        == 422
    )


def test_vitals_crud_pagination_filters_and_isolation(client, fake_db, monkeypatch):
    _mock_users_and_tokens(
        monkeypatch,
        {
            "mom-a": {
                "uid": "mom-a",
                "role": "mom",
                "family_id": None,
                "deletion_status": "active",
            },
            "mom-b": {
                "uid": "mom-b",
                "role": "mom",
                "family_id": "fam-b",
                "deletion_status": "active",
            },
        },
    )
    mom_a = {"Authorization": "Bearer mom-a"}
    mom_b = {"Authorization": "Bearer mom-b"}
    base = datetime.now(timezone.utc) - timedelta(days=3)

    v1 = client.post(
        "/api/v1/vitals",
        headers=mom_a,
        json={
            "vital_type": "weight",
            "numeric_value": 62.0,
            "unit": "kg",
            "recorded_at": base.isoformat(),
        },
    )
    assert v1.status_code == 201
    v1_id = v1.json()["vital"]["vital_id"]
    assert v1.json()["vital"]["family_id"] is None

    v2 = client.post(
        "/api/v1/vitals",
        headers=mom_a,
        json={
            "vital_type": "blood_pressure",
            "systolic": 118,
            "diastolic": 76,
            "unit": "mmHg",
            "recorded_at": (base + timedelta(days=1)).isoformat(),
        },
    )
    assert v2.status_code == 201
    v2_id = v2.json()["vital"]["vital_id"]

    v3 = client.post(
        "/api/v1/vitals",
        headers=mom_a,
        json={
            "vital_type": "heart_rate",
            "numeric_value": 76,
            "unit": "bpm",
            "recorded_at": (base + timedelta(days=2)).isoformat(),
        },
    )
    assert v3.status_code == 201
    v3_id = v3.json()["vital"]["vital_id"]

    # Cross-user denial
    assert client.get(f"/api/v1/vitals/{v1_id}", headers=mom_b).status_code == 403
    assert (
        client.patch(
            f"/api/v1/vitals/{v1_id}",
            headers=mom_b,
            json={"numeric_value": 65.0},
        ).status_code
        == 403
    )
    assert client.delete(f"/api/v1/vitals/{v1_id}", headers=mom_b).status_code == 403

    # Pagination
    page1 = client.get("/api/v1/vitals?limit=2", headers=mom_a)
    assert page1.status_code == 200
    assert page1.json()["total_count"] == 3
    assert page1.json()["has_more"] is True
    assert [v["vital_id"] for v in page1.json()["vitals"]] == [v3_id, v2_id]

    page2 = client.get(
        f"/api/v1/vitals?limit=2&cursor={page1.json()['next_cursor']}",
        headers=mom_a,
    )
    assert page2.status_code == 200
    assert page2.json()["has_more"] is False
    assert [v["vital_id"] for v in page2.json()["vitals"]] == [v1_id]

    # Filter by type
    bp_list = client.get("/api/v1/vitals?vital_type=blood_pressure", headers=mom_a)
    assert bp_list.status_code == 200
    assert bp_list.json()["total_count"] == 1
    assert bp_list.json()["vitals"][0]["vital_id"] == v2_id

    # Update valid and invalid
    assert (
        client.patch(
            f"/api/v1/vitals/{v2_id}",
            headers=mom_a,
            json={"systolic": 70},
        ).status_code
        == 400
    )
    patched = client.patch(
        f"/api/v1/vitals/{v2_id}",
        headers=mom_a,
        json={"systolic": 120, "diastolic": 78},
    )
    assert patched.status_code == 200
    assert patched.json()["vital"]["systolic"] == 120

    # Soft delete
    deleted = client.delete(f"/api/v1/vitals/{v3_id}", headers=mom_a)
    assert deleted.status_code == 200
    assert deleted.json()["vital"]["is_deleted"] is True
    assert client.get(f"/api/v1/vitals/{v3_id}", headers=mom_a).status_code == 404
    assert client.get("/api/v1/vitals", headers=mom_a).json()["total_count"] == 2

    # Invalid ID and validation errors
    assert client.get("/api/v1/vitals/bad..id", headers=mom_a).status_code == 400
    assert client.get("/api/v1/vitals/%20%20", headers=mom_a).status_code == 400
    assert (
        client.post(
            "/api/v1/vitals",
            headers=mom_a,
            json={
                "vital_type": "blood_pressure",
                "systolic": 70,
                "diastolic": 90,
                "unit": "mmHg",
                "recorded_at": base.isoformat(),
            },
        ).status_code
        == 422
    )
