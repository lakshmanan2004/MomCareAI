from datetime import date

from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.family_repository import FamilyRepository
from app.repositories.health_record_repository import HealthRecordRepository
from app.repositories.sharing_repository import SharingRepository
from app.repositories.user_repository import UserRepository
from app.services.storage_service import StorageService
from tests.test_health_records_and_vitals import _FakeFirestoreClient


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    db = _FakeFirestoreClient()
    monkeypatch.setattr(
        "app.repositories.health_record_repository.get_firestore_client",
        lambda: db,
    )
    monkeypatch.setattr(
        "app.repositories.sharing_repository.get_firestore_client", lambda: db
    )

    users = {
        "mom-1": {"uid": "mom-1", "role": "mom", "family_id": "fam-1"},
        "dad-1": {"uid": "dad-1", "role": "dad", "family_id": "fam-1"},
        "dad-2": {"uid": "dad-2", "role": "dad", "family_id": "fam-2"},
    }
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: users.get(uid))
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {"uid": token, "email_verified": True},
    )
    monkeypatch.setattr(
        FamilyRepository,
        "get_family",
        lambda family_id: {
            "family_id": family_id,
            "mom_uid": "mom-1",
            "dad_uid": "dad-1",
            "owner_uid": "mom-1",
            "mom_account_status": "active",
            "dad_account_status": "active",
            "status": "active",
        } if family_id == "fam-1" else None,
    )
    permissions = {"health_records": True}
    monkeypatch.setattr(
        SharingRepository, "get_permissions", lambda family_id: permissions
    )
    monkeypatch.setattr(
        SharingRepository,
        "create_default_permissions",
        lambda family_id: {"health_records": False},
    )
    return TestClient(app), db, permissions


def _headers(uid: str) -> dict[str, str]:
    return {"Authorization": f"Bearer {uid}"}


def _make_record(family_id: str = "fam-1") -> dict:
    return HealthRecordRepository.create_record(
        owner_uid="mom-1",
        family_id=family_id,
        record_id=f"test-record-{family_id}",
        payload={
            "title": "Shared only by permission",
            "category": "lab_reports",
            "record_date": date(2026, 12, 17),
            "attachment": {
                "file_name": "synthetic.pdf",
                "file_type": "PDF",
                "content_type": "application/pdf",
                "size_bytes": 8,
                "storage_path": f"health_records/mom-1/test-record-{family_id}/file.pdf",
            },
        },
    )


def test_mom_record_creation_persists_family_id_for_future_sharing(client):
    api, _, _ = client
    response = api.post(
        "/api/v1/health-records",
        headers=_headers("mom-1"),
        json={
            "title": "Mom-owned record",
            "category": "lab_reports",
            "record_date": "2026-12-17",
        },
    )

    assert response.status_code == 201
    assert response.json()["record"]["owner_uid"] == "mom-1"
    assert response.json()["record"]["family_id"] == "fam-1"


def test_dad_reads_records_and_attachment_only_with_mom_permission(client, monkeypatch):
    api, _, permissions = client
    record = _make_record()
    downloaded = []

    def download(path):
        downloaded.append(path)
        return b"%PDF-test"

    monkeypatch.setattr(StorageService, "download_attachment", download)
    dad_headers = _headers("dad-1")

    listed = api.get("/api/v1/health-records", headers=dad_headers)
    assert listed.status_code == 200
    assert [item["record_id"] for item in listed.json()["records"]] == [
        record["record_id"]
    ]
    assert listed.json()["records"][0]["owner_uid"] is None
    assert listed.json()["records"][0]["family_id"] is None

    detail = api.get(
        f"/api/v1/health-records/{record['record_id']}", headers=dad_headers
    )
    assert detail.status_code == 200
    assert detail.json()["record"]["title"] == "Shared only by permission"
    assert detail.json()["record"]["owner_uid"] is None
    assert detail.json()["record"]["family_id"] is None

    attachment = api.get(
        f"/api/v1/health-records/{record['record_id']}/attachment",
        headers=dad_headers,
    )
    assert attachment.status_code == 200
    assert attachment.content == b"%PDF-test"
    assert len(downloaded) == 1

    # Dad may read shared records, but all mutations stay Mom-only.
    assert api.post(
        "/api/v1/health-records",
        headers=dad_headers,
        json={"title": "Dad write", "category": "lab_reports", "record_date": "2026-12-17"},
    ).status_code == 403
    assert api.patch(
        f"/api/v1/health-records/{record['record_id']}",
        headers=dad_headers,
        json={"title": "Dad edit"},
    ).status_code == 403
    assert api.delete(
        f"/api/v1/health-records/{record['record_id']}", headers=dad_headers
    ).status_code == 403

    permissions["health_records"] = False
    assert api.get("/api/v1/health-records", headers=dad_headers).status_code == 403
    assert api.get(
        f"/api/v1/health-records/{record['record_id']}", headers=dad_headers
    ).status_code == 403
    assert api.get(
        f"/api/v1/health-records/{record['record_id']}/attachment",
        headers=dad_headers,
    ).status_code == 403
    assert len(downloaded) == 1

    permissions["health_records"] = True
    HealthRecordRepository.update_record(
        record["record_id"],
        "mom-1",
        update_data={
            "attachment": {
                **record["attachment"],
                "storage_path": "health_records/mom-1/another-record/private.pdf",
            }
        },
    )
    assert api.get(
        f"/api/v1/health-records/{record['record_id']}/attachment",
        headers=dad_headers,
    ).status_code == 403
    assert len(downloaded) == 1


def test_dad_cannot_read_records_outside_active_family(client):
    api, _, _ = client
    record = _make_record(family_id="fam-2")
    dad_headers = _headers("dad-1")

    assert api.get("/api/v1/health-records", headers=dad_headers).json()["records"] == []
    assert api.get(
        f"/api/v1/health-records/{record['record_id']}", headers=dad_headers
    ).status_code == 404

    other_dad = _headers("dad-2")
    assert api.get("/api/v1/health-records", headers=other_dad).status_code == 404


def test_mom_toggle_immediately_controls_synthetic_dad_access(client, monkeypatch):
    api, _, permissions = client
    permissions["health_records"] = False
    monkeypatch.setattr(SharingRepository, "update_permissions",
                        lambda fid, data: permissions.update(data) or permissions)
    record = _make_record()
    url = "/api/v1/families/fam-1/sharing"
    detail = "/api/v1/health-records/" + record["record_id"]
    assert api.patch(url, headers=_headers("dad-1"), json={"health_records": True}).status_code == 403
    assert api.get(detail, headers=_headers("dad-1")).status_code == 403
    for allowed in (True, False):
        response = api.patch(url, headers=_headers("mom-1"), json={"health_records": allowed})
        assert response.status_code == 200
        assert api.get(detail, headers=_headers("dad-1")).status_code == (200 if allowed else 403)
        assert api.get(detail, headers=_headers("dad-2")).status_code != 200
