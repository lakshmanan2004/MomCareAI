from fastapi.testclient import TestClient
import httpx
import pytest

from app.core.config import settings
from app.main import app
from app.repositories.health_record_repository import HealthRecordRepository
from app.repositories.user_repository import UserRepository
from app.repositories.vitals_repository import VitalsRepository
from app.schemas.health_records import MAX_ATTACHMENT_BYTES
from app.services.user_service import UserService
from tests.test_health_records_and_vitals import _FakeFirestoreClient


PDF_BYTES = b"%PDF-1.4\n%test\n"
JPEG_BYTES = b"\xff\xd8\xff\xe0\x00\x10JFIF"
PNG_BYTES = b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
WEBP_BYTES = b"RIFF\x24\x00\x00\x00WEBPVP8 "


class _FakeSupabaseResponse:
    def __init__(self, status_code: int, content: bytes = b""):
        self.status_code = status_code
        self.content = content


class _FakeSupabaseClient:
    def __init__(self, storage_map: dict[str, tuple[bytes, str]], behavior: dict | None = None):
        self._storage = storage_map
        self._behavior = behavior or {}

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        return False

    def post(self, url: str, headers: dict | None = None, content: bytes = b""):
        if self._behavior.get("upload_timeout"):
            raise httpx.ReadTimeout("Timed out")
        if self._behavior.get("upload_error"):
            return _FakeSupabaseResponse(500)
        key = url.split("/storage/v1/object/health-records/", 1)[1]
        self._storage[key] = (content, (headers or {}).get("Content-Type", "application/octet-stream"))
        return _FakeSupabaseResponse(200)

    def get(self, url: str, headers: dict | None = None):
        if self._behavior.get("download_timeout"):
            raise httpx.ReadTimeout("Timed out")
        if self._behavior.get("download_error"):
            return _FakeSupabaseResponse(502)
        key = url.split("/storage/v1/object/health-records/", 1)[1]
        if key not in self._storage:
            return _FakeSupabaseResponse(404)
        data, _ = self._storage[key]
        return _FakeSupabaseResponse(200, data)

    def delete(self, url: str, headers: dict | None = None):
        if self._behavior.get("delete_timeout"):
            raise httpx.ReadTimeout("Timed out")
        if self._behavior.get("delete_error"):
            return _FakeSupabaseResponse(500)
        key = url.split("/storage/v1/object/health-records/", 1)[1]
        self._storage.pop(key, None)
        return _FakeSupabaseResponse(200)


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    yield TestClient(app)


@pytest.fixture
def fake_db(monkeypatch):
    db = _FakeFirestoreClient()
    for target in (
        "app.repositories.health_record_repository.get_firestore_client",
        "app.repositories.vitals_repository.get_firestore_client",
        "app.repositories.user_repository.get_firestore_client",
        "app.repositories.family_repository.get_firestore_client",
    ):
        monkeypatch.setattr(target, lambda: db)
    monkeypatch.setattr(
        UserRepository,
        "create_deletion_request",
        lambda uid: db.collections.setdefault("account_deletion_requests", {}).setdefault(
            uid,
            {
                "uid": uid,
                "status": "pending",
                "auth_deleted": False,
                "cleanup_completed": False,
            },
        ),
    )
    monkeypatch.setattr(
        UserRepository,
        "get_deletion_request",
        lambda uid: db.collections.get("account_deletion_requests", {}).get(uid),
    )
    monkeypatch.setattr(
        UserRepository,
        "update_deletion_request",
        lambda uid, data: db.collections.setdefault("account_deletion_requests", {})
        .setdefault(uid, {"uid": uid})
        .update(data),
    )
    monkeypatch.setattr(
        UserRepository,
        "delete_user",
        lambda uid: db.collections.get("users", {}).pop(uid, None),
    )
    return db


@pytest.fixture
def supabase_env(monkeypatch):
    monkeypatch.setattr(settings, "SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.setattr(settings, "SUPABASE_SERVICE_ROLE_KEY", "test-service-role-key")
    monkeypatch.setattr(settings, "SUPABASE_STORAGE_BUCKET", "health-records")
    storage_map: dict[str, tuple[bytes, str]] = {}
    behavior: dict = {}

    def client_factory(*args, **kwargs):
        return _FakeSupabaseClient(storage_map, behavior)

    monkeypatch.setattr("app.services.storage_service.httpx.Client", client_factory)
    return storage_map, behavior


def _mock_users(monkeypatch, users_by_uid: dict[str, dict]):
    def verify_token(token: str, **_kwargs):
        if token not in users_by_uid:
            raise Exception("Invalid token")
        return {"uid": token, "email": f"{token}@example.com", "email_verified": True}

    monkeypatch.setattr("app.core.security.auth.verify_id_token", verify_token)
    monkeypatch.setattr(UserRepository, "get_user", lambda uid: users_by_uid.get(uid))


def _create_record(client: TestClient, headers: dict) -> str:
    res = client.post(
        "/api/v1/health-records",
        headers=headers,
        json={
            "title": "Lab Report",
            "category": "lab_reports",
            "record_date": "2026-12-01",
        },
    )
    assert res.status_code == 201
    return res.json()["record"]["record_id"]


@pytest.mark.parametrize(
    ("filename", "payload", "mime", "expected_type"),
    [
        ("scan.pdf", PDF_BYTES, "application/pdf", "PDF"),
        ("photo.jpg", JPEG_BYTES, "image/jpeg", "JPEG"),
        ("photo.png", PNG_BYTES, "image/png", "PNG"),
        ("photo.webp", WEBP_BYTES, "image/webp", "WEBP"),
    ],
)
def test_upload_download_delete_all_allowed_formats(
    client, fake_db, supabase_env, monkeypatch, filename, payload, mime, expected_type
):
    storage_map, _ = supabase_env
    _mock_users(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )
    headers = {"Authorization": "Bearer mom-1"}
    record_id = _create_record(client, headers)

    up = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": (filename, payload, mime)},
    )
    assert up.status_code == 200
    att = up.json()["record"]["attachment"]
    assert att["file_type"] == expected_type
    assert att["storage_path"].startswith(f"health_records/mom-1/{record_id}/")
    assert att["storage_path"] in storage_map

    dl = client.get(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
    )
    assert dl.status_code == 200
    assert dl.content == payload
    assert dl.headers["content-type"].startswith(mime)
    assert "attachment;" in dl.headers["content-disposition"]

    rm = client.delete(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
    )
    assert rm.status_code == 200
    assert rm.json()["record"]["attachment"] is None
    assert att["storage_path"] not in storage_map


def test_invalid_signature_mime_spoofing_and_oversized_rejected(
    client, fake_db, supabase_env, monkeypatch
):
    storage_map, _ = supabase_env
    _mock_users(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )
    headers = {"Authorization": "Bearer mom-1"}
    record_id = _create_record(client, headers)

    # Invalid file signature
    bad_sig = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": ("malware.pdf", b"MZ\x90\x00notapdf", "application/pdf")},
    )
    assert bad_sig.status_code == 400

    # MIME spoofing (PNG bytes claiming application/pdf)
    spoof = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": ("fake.pdf", PNG_BYTES, "application/pdf")},
    )
    assert spoof.status_code == 400

    # Oversized upload (> 20 MB)
    oversized = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={
            "file": (
                "huge.pdf",
                PDF_BYTES + (b"0" * MAX_ATTACHMENT_BYTES),
                "application/pdf",
            )
        },
    )
    assert oversized.status_code == 413
    assert len(storage_map) == 0


def test_attachment_auth_and_cross_user_isolation(
    client, fake_db, supabase_env, monkeypatch
):
    _mock_users(
        monkeypatch,
        {
            "mom-a": {"uid": "mom-a", "role": "mom", "deletion_status": "active"},
            "mom-b": {"uid": "mom-b", "role": "mom", "deletion_status": "active"},
            "dad-1": {"uid": "dad-1", "role": "dad", "family_id": "fam-1", "deletion_status": "active"},
        },
    )
    mom_a = {"Authorization": "Bearer mom-a"}
    mom_b = {"Authorization": "Bearer mom-b"}
    dad = {"Authorization": "Bearer dad-1"}
    record_id = _create_record(client, mom_a)

    # Unauthenticated
    assert client.post(f"/api/v1/health-records/{record_id}/attachment").status_code == 401
    assert client.get(f"/api/v1/health-records/{record_id}/attachment").status_code == 401

    # Dad denied
    assert (
        client.post(
            f"/api/v1/health-records/{record_id}/attachment",
            headers=dad,
            files={"file": ("scan.pdf", PDF_BYTES, "application/pdf")},
        ).status_code
        == 403
    )

    # Upload by Mom A
    up = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=mom_a,
        files={"file": ("scan.pdf", PDF_BYTES, "application/pdf")},
    )
    assert up.status_code == 200

    # Cross-user Mom B denied on upload, download, delete
    assert (
        client.post(
            f"/api/v1/health-records/{record_id}/attachment",
            headers=mom_b,
            files={"file": ("scan.pdf", PDF_BYTES, "application/pdf")},
        ).status_code
        == 403
    )
    assert client.get(f"/api/v1/health-records/{record_id}/attachment", headers=mom_b).status_code == 403
    assert client.delete(f"/api/v1/health-records/{record_id}/attachment", headers=mom_b).status_code == 403


def test_attachment_replacement_and_supabase_errors_and_missing_config(
    client, fake_db, supabase_env, monkeypatch
):
    storage_map, behavior = supabase_env
    _mock_users(
        monkeypatch,
        {"mom-1": {"uid": "mom-1", "role": "mom", "deletion_status": "active"}},
    )
    headers = {"Authorization": "Bearer mom-1"}
    record_id = _create_record(client, headers)

    # First upload
    r1 = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": ("first.pdf", PDF_BYTES, "application/pdf")},
    )
    assert r1.status_code == 200
    path1 = r1.json()["record"]["attachment"]["storage_path"]

    # Replacement deletes old object
    r2 = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": ("second.png", PNG_BYTES, "image/png")},
    )
    assert r2.status_code == 200
    path2 = r2.json()["record"]["attachment"]["storage_path"]
    assert path1 not in storage_map
    assert path2 in storage_map

    # Upload failure leaves metadata unchanged
    behavior["upload_timeout"] = True
    r3 = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": ("third.jpg", JPEG_BYTES, "image/jpeg")},
    )
    assert r3.status_code == 504
    behavior["upload_timeout"] = False
    rec = HealthRecordRepository.get_record(record_id, "mom-1")
    assert rec["attachment"]["storage_path"] == path2

    # Download upstream error -> 502
    behavior["download_error"] = True
    assert client.get(f"/api/v1/health-records/{record_id}/attachment", headers=headers).status_code == 502
    behavior["download_error"] = False

    # Missing config -> 503
    monkeypatch.setattr(settings, "SUPABASE_SERVICE_ROLE_KEY", "")
    assert (
        client.get(f"/api/v1/health-records/{record_id}/attachment", headers=headers).status_code
        == 503
    )


def test_account_deletion_cleans_up_attachments_and_retries_on_storage_failure(
    client, fake_db, supabase_env, monkeypatch
):
    storage_map, behavior = supabase_env
    _mock_users(
        monkeypatch,
        {"mom-del": {"uid": "mom-del", "role": "mom", "deletion_status": "active"}},
    )
    fake_db.collections.setdefault("users", {})["mom-del"] = {
        "uid": "mom-del",
        "role": "mom",
        "deletion_status": "active",
    }
    headers = {"Authorization": "Bearer mom-del"}
    record_id = _create_record(client, headers)

    up = client.post(
        f"/api/v1/health-records/{record_id}/attachment",
        headers=headers,
        files={"file": ("report.pdf", PDF_BYTES, "application/pdf")},
    )
    assert up.status_code == 200
    storage_path = up.json()["record"]["attachment"]["storage_path"]

    vital_res = client.post(
        "/api/v1/vitals",
        headers=headers,
        json={
            "vital_type": "weight",
            "numeric_value": 62.5,
            "unit": "kg",
            "recorded_at": "2026-12-10T10:00:00Z",
        },
    )
    assert vital_res.status_code == 201
    vital_id = vital_res.json()["vital"]["vital_id"]

    monkeypatch.setattr("app.services.user_service.auth.delete_user", lambda uid: None)

    # Storage failure leaves a recoverable failed request while Firebase Auth remains active.
    behavior["delete_error"] = True
    with pytest.raises(Exception) as exc:
        UserService.delete_account("mom-del")
    assert getattr(exc.value, "status_code", None) == 500
    req = UserRepository.get_deletion_request("mom-del")
    assert req["status"] == "cleanup_pending"
    assert storage_path in storage_map

    # Retry succeeds and cleans up storage + health records + vitals.
    behavior["delete_error"] = False
    res = UserService.delete_account("mom-del")
    assert res["status"] == "completed"
    assert storage_path not in storage_map
    assert HealthRecordRepository.get_record(record_id, "mom-del") is None
    assert HealthRecordRepository.get_record(record_id, "mom-del", include_deleted=True) is None
    assert VitalsRepository.get_vital(vital_id, "mom-del") is None
    assert VitalsRepository.get_vital(vital_id, "mom-del", include_deleted=True) is None
