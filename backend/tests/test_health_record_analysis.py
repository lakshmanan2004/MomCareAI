from datetime import date, datetime, timezone

from fastapi.testclient import TestClient

from app.core.security import get_current_user
from app.main import app
from app.repositories.health_record_repository import HealthRecordRepository
from app.repositories.user_repository import UserRepository
from app.services.ai_service import AIService
from app.services.storage_service import StorageService


def _fake_record(
    *,
    record_id: str = "rec-1",
    owner_uid: str = "mom-1",
    description: str = "Routine blood test notes",
    attachment: dict | None = None,
    ai_analysis: dict | None = None,
) -> dict:
    now = datetime(2026, 12, 18, 10, 0, tzinfo=timezone.utc)
    return {
        "record_id": record_id,
        "owner_uid": owner_uid,
        "family_id": "fam-1",
        "title": "CBC Blood Report",
        "category": "blood_test_reports",
        "record_date": date(2026, 12, 15),
        "doctor_or_hospital": "City Care Hospital",
        "description": description,
        "attachment": attachment,
        "ai_analysis": ai_analysis,
        "is_deleted": False,
        "deleted_at": None,
        "created_at": now,
        "updated_at": now,
    }


def _fake_analysis(language: str = "en") -> dict:
    return {
        "summary": "Hemoglobin is slightly below typical pregnancy range."
        if language == "en"
        else "ஹீமோகுளோபின் அளவு சற்று குறைவாக உள்ளது.",
        "key_values": [
            {
                "label": "Hemoglobin",
                "value": "10.6",
                "unit": "g/dL",
                "status": "low",
            }
        ],
        "flags_to_discuss": ["Ask your doctor about low hemoglobin level."],
        "suggested_questions": ["Should I adjust my iron-rich diet or supplements?"],
        "disclaimer": "Educational summary only — not a medical diagnosis or prescription.",
        "language": language,
        "analyzed_at": datetime(2026, 12, 18, 10, 5, tzinfo=timezone.utc),
        "has_urgent_warning": False,
    }


def test_mom_analyze_attachment_and_uses_cache(monkeypatch):
    state = {
        "record": _fake_record(
            attachment={
                "file_name": "cbc.pdf",
                "file_type": "PDF",
                "content_type": "application/pdf",
                "size_bytes": 1200,
                "storage_path": "health_records/mom-1/rec-1/cbc.pdf",
            }
        ),
        "ai_calls": 0,
        "download_calls": 0,
    }

    monkeypatch.setattr(
        HealthRecordRepository,
        "get_record",
        lambda record_id, owner_uid, include_deleted=False: state["record"]
        if record_id == "rec-1" and owner_uid == "mom-1"
        else None,
    )

    def _download(path: str) -> bytes:
        state["download_calls"] += 1
        assert path == "health_records/mom-1/rec-1/cbc.pdf"
        return b"%PDF-1.4 fake"

    def _analyze(**kwargs) -> dict:
        state["ai_calls"] += 1
        assert kwargs["file_bytes"] == b"%PDF-1.4 fake"
        assert kwargs["mime_type"] == "application/pdf"
        return _fake_analysis(kwargs["language"])

    def _save(record_id: str, owner_uid: str, analysis: dict) -> dict:
        state["record"] = {**state["record"], "ai_analysis": analysis}
        return state["record"]

    monkeypatch.setattr(StorageService, "download_attachment", _download)
    monkeypatch.setattr(AIService, "get_verified_pregnancy_context", lambda uid, role: (24, {"trimester": "Second Trimester"}))
    monkeypatch.setattr(AIService, "analyze_health_record_document", _analyze)
    monkeypatch.setattr(HealthRecordRepository, "save_ai_analysis", _save)

    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {
            "uid": uid,
            "role": "mom",
            "family_id": "fam-1",
            "account_status": "active",
        },
    )
    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "mom-1",
        "role": "mom",
        "family_id": "fam-1",
        "account_status": "active",
    }
    try:
        client = TestClient(app)
        first = client.post("/api/v1/health-records/rec-1/analyze", json={"language": "en"})
        assert first.status_code == 200
        body = first.json()
        assert body["success"] is True
        assert body["cached"] is False
        assert body["analysis"]["key_values"][0]["label"] == "Hemoglobin"
        assert state["ai_calls"] == 1
        assert state["download_calls"] == 1

        second = client.post("/api/v1/health-records/rec-1/analyze", json={"language": "en"})
        assert second.status_code == 200
        assert second.json()["cached"] is True
        assert state["ai_calls"] == 1

        forced = client.post(
            "/api/v1/health-records/rec-1/analyze",
            json={"language": "ta", "force": False},
        )
        assert forced.status_code == 200
        assert forced.json()["cached"] is False
        assert forced.json()["analysis"]["language"] == "ta"
        assert state["ai_calls"] == 2
    finally:
        app.dependency_overrides.clear()


def test_dad_cannot_analyze_health_record(monkeypatch):
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {
            "uid": uid,
            "role": "dad",
            "family_id": "fam-1",
            "account_status": "active",
        },
    )
    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "dad-1",
        "role": "dad",
        "family_id": "fam-1",
        "account_status": "active",
    }
    try:
        client = TestClient(app)
        response = client.post("/api/v1/health-records/rec-1/analyze", json={"language": "en"})
        assert response.status_code == 403
    finally:
        app.dependency_overrides.clear()


def test_analyze_requires_attachment_or_description(monkeypatch):
    monkeypatch.setattr(
        HealthRecordRepository,
        "get_record",
        lambda record_id, owner_uid, include_deleted=False: _fake_record(
            description="",
            attachment=None,
        ),
    )
    monkeypatch.setattr(
        UserRepository,
        "get_user",
        lambda uid: {
            "uid": uid,
            "role": "mom",
            "family_id": "fam-1",
            "account_status": "active",
        },
    )
    app.dependency_overrides[get_current_user] = lambda: {
        "uid": "mom-1",
        "role": "mom",
        "family_id": "fam-1",
        "account_status": "active",
    }
    try:
        client = TestClient(app)
        response = client.post("/api/v1/health-records/rec-1/analyze", json={"language": "en"})
        assert response.status_code == 400
    finally:
        app.dependency_overrides.clear()


def test_parse_json_object_strips_markdown_fence():
    raw = '```json\n{"summary": "All looks clear.", "key_values": []}\n```'
    parsed = AIService._parse_json_object(raw)
    assert parsed["summary"] == "All looks clear."
    assert parsed["key_values"] == []
