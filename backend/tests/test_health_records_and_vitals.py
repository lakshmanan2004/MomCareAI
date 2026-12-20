from datetime import date, datetime, timedelta, timezone
from pydantic import ValidationError
import pytest

from app.repositories.health_record_repository import HealthRecordRepository
from app.repositories.vitals_repository import VitalsRepository
from app.schemas.health_records import (
    AttachmentMetadata,
    HealthRecordCreate,
    HealthRecordListResponse,
    HealthRecordResponse,
    HealthRecordUpdate,
)
from app.schemas.vitals import (
    VitalCreate,
    VitalListResponse,
    VitalResponse,
    VitalUpdate,
)


class _FakeSnapshot:
    def __init__(self, doc_id: str, data: dict | None):
        self.id = doc_id
        self._data = dict(data) if data is not None else None
        self.exists = data is not None

    def to_dict(self):
        return dict(self._data) if self._data is not None else None


class _FakeDocumentRef:
    def __init__(self, store: dict, doc_id: str):
        self._store = store
        self._doc_id = doc_id

    def set(self, data: dict):
        self._store[self._doc_id] = dict(data)

    def get(self):
        return _FakeSnapshot(self._doc_id, self._store.get(self._doc_id))

    def update(self, data: dict):
        if self._doc_id not in self._store:
            raise KeyError("Missing document")
        self._store[self._doc_id] = {**self._store[self._doc_id], **data}

    def delete(self):
        self._store.pop(self._doc_id, None)


class _FakeQuery:
    def __init__(self, store: dict, filters: list[tuple[str, str, object]] | None = None):
        self._store = store
        self._filters = list(filters or [])

    def where(self, field: str, op: str, value: object):
        return _FakeQuery(self._store, [*self._filters, (field, op, value)])

    def limit(self, count: int):
        return self

    def stream(self):
        results = []
        for doc_id, data in self._store.items():
            matched = True
            for field, op, value in self._filters:
                if op == "==" and data.get(field) != value:
                    matched = False
                    break
            if matched:
                results.append(_FakeSnapshot(doc_id, data))
        return results


class _FakeCollection:
    def __init__(self, store: dict):
        self._store = store

    def document(self, doc_id: str):
        return _FakeDocumentRef(self._store, doc_id)

    def where(self, field: str, op: str, value: object):
        return _FakeQuery(self._store).where(field, op, value)


class _FakeFirestoreClient:
    def __init__(self):
        self.collections: dict[str, dict[str, dict]] = {}

    def collection(self, name: str):
        store = self.collections.setdefault(name, {})
        return _FakeCollection(store)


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
    return db


def test_health_record_schema_validation_and_security():
    valid = HealthRecordCreate(
        title="  CBC Blood Test  ",
        category="blood_test_reports",
        record_date=date(2026, 12, 1),
        doctor_or_hospital="  Apollo Clinic ",
        description="  Routine checkup ",
        attachment=AttachmentMetadata(
            file_name="cbc.pdf",
            file_type="PDF",
            content_type="application/pdf",
            size_bytes=204800,
            storage_path="health_records/mom-1/rec-1/cbc.pdf",
        ),
    )
    assert valid.title == "CBC Blood Test"
    assert valid.doctor_or_hospital == "Apollo Clinic"

    # Rejects client-supplied owner_uid
    with pytest.raises(ValidationError):
        HealthRecordCreate(
            owner_uid="attacker-uid",
            title="Scan",
            category="lab_reports",
            record_date=date(2026, 12, 1),
        )

    # Rejects public URLs or data URIs in attachment metadata
    with pytest.raises(ValidationError):
        AttachmentMetadata(
            file_name="scan.png",
            file_type="PNG",
            storage_path="https://public.example.com/scan.png",
        )
    with pytest.raises(ValidationError):
        AttachmentMetadata(
            file_name="scan.png",
            file_type="PNG",
            storage_path="data:image/png;base64,AAAA",
        )

    # Rejects far-future record_date
    with pytest.raises(ValidationError):
        HealthRecordCreate(
            title="Future scan",
            category="ultrasound_scan_reports",
            record_date=date.today() + timedelta(days=30),
        )

    # Rejects empty update
    with pytest.raises(ValidationError):
        HealthRecordUpdate()


def test_vital_schema_blood_pressure_unit_and_timestamp_validation():
    now = datetime.now(timezone.utc)

    bp = VitalCreate(
        vital_type="blood_pressure",
        systolic=118,
        diastolic=76,
        unit="mmHg",
        recorded_at=now,
        notes="Resting",
    )
    assert bp.systolic == 118
    assert bp.diastolic == 76
    assert bp.numeric_value is None

    # Blood pressure: systolic <= diastolic rejected
    with pytest.raises(ValidationError):
        VitalCreate(
            vital_type="blood_pressure",
            systolic=80,
            diastolic=90,
            unit="mmHg",
            recorded_at=now,
        )

    # Blood pressure: numeric_value rejected
    with pytest.raises(ValidationError):
        VitalCreate(
            vital_type="blood_pressure",
            numeric_value=120,
            systolic=120,
            diastolic=80,
            unit="mmHg",
            recorded_at=now,
        )

    # Unsupported unit rejected without silently modifying
    with pytest.raises(ValidationError):
        VitalCreate(
            vital_type="weight",
            numeric_value=62.4,
            unit="stones",
            recorded_at=now,
        )

    # Implausible measurement rejected
    with pytest.raises(ValidationError):
        VitalCreate(
            vital_type="heart_rate",
            numeric_value=400,
            unit="bpm",
            recorded_at=now,
        )

    # Naive or future timestamps rejected
    with pytest.raises(ValidationError):
        VitalCreate(
            vital_type="weight",
            numeric_value=62.0,
            unit="kg",
            recorded_at=datetime(2026, 12, 1, 10, 0),
        )
    with pytest.raises(ValidationError):
        VitalCreate(
            vital_type="weight",
            numeric_value=62.0,
            unit="kg",
            recorded_at=now + timedelta(hours=2),
        )

    # Client-supplied owner_uid rejected
    with pytest.raises(ValidationError):
        VitalCreate(
            owner_uid="other-uid",
            vital_type="weight",
            numeric_value=62.0,
            unit="kg",
            recorded_at=now,
        )

    # Empty VitalUpdate rejected
    with pytest.raises(ValidationError):
        VitalUpdate()


def test_health_record_crud_isolation_pagination_and_soft_delete(fake_db):
    # Mom without family_id
    rec1 = HealthRecordRepository.create_record(
        owner_uid="mom-no-fam",
        family_id=None,
        payload=HealthRecordCreate(
            title="Week 12 Scan",
            category="ultrasound_scan_reports",
            record_date=date(2026, 10, 10),
            doctor_or_hospital="City Care",
        ).model_dump(),
        record_id="rec-1",
    )
    rec2 = HealthRecordRepository.create_record(
        owner_uid="mom-no-fam",
        family_id=None,
        payload=HealthRecordCreate(
            title="Iron Prescription",
            category="prescriptions",
            record_date=date(2026, 11, 5),
        ).model_dump(),
        record_id="rec-2",
    )
    rec3 = HealthRecordRepository.create_record(
        owner_uid="mom-no-fam",
        family_id=None,
        payload=HealthRecordCreate(
            title="Glucose Test",
            category="lab_reports",
            record_date=date(2026, 12, 1),
            attachment=AttachmentMetadata(
                file_name="glucose.pdf",
                file_type="PDF",
                storage_path="health_records/mom-no-fam/rec-3/glucose.pdf",
            ),
        ).model_dump(),
        record_id="rec-3",
    )
    # Another user's record
    HealthRecordRepository.create_record(
        owner_uid="mom-other",
        family_id="fam-99",
        payload=HealthRecordCreate(
            title="Private Note",
            category="doctor_visit_notes",
            record_date=date(2026, 12, 2),
        ).model_dump(),
        record_id="rec-other",
    )

    assert rec1["family_id"] is None
    assert HealthRecordResponse(**rec1).owner_uid == "mom-no-fam"

    # Owner isolation on get, update, delete
    with pytest.raises(PermissionError):
        HealthRecordRepository.get_record("rec-other", "mom-no-fam")
    with pytest.raises(PermissionError):
        HealthRecordRepository.update_record(
            "rec-other", "mom-no-fam", {"title": "Tampered"}
        )
    with pytest.raises(PermissionError):
        HealthRecordRepository.delete_record("rec-other", "mom-no-fam")

    # Pagination
    page1 = HealthRecordRepository.list_records(owner_uid="mom-no-fam", limit=2)
    assert page1["total_count"] == 3
    assert len(page1["records"]) == 2
    assert page1["has_more"] is True
    assert [r["record_id"] for r in page1["records"]] == ["rec-3", "rec-2"]

    page2 = HealthRecordRepository.list_records(
        owner_uid="mom-no-fam", limit=2, cursor=page1["next_cursor"]
    )
    assert len(page2["records"]) == 1
    assert page2["has_more"] is False
    assert page2["records"][0]["record_id"] == "rec-1"
    assert HealthRecordListResponse(**page2).total_count == 3

    # Category & date filtering
    filtered = HealthRecordRepository.list_records(
        owner_uid="mom-no-fam",
        category="prescriptions",
        start_date=date(2026, 11, 1),
        end_date=date(2026, 11, 30),
    )
    assert filtered["total_count"] == 1
    assert filtered["records"][0]["record_id"] == "rec-2"

    # Update & clear attachment
    updated = HealthRecordRepository.update_record(
        "rec-3",
        "mom-no-fam",
        {"title": "Updated Glucose Test"},
        clear_attachment=True,
    )
    assert updated is not None
    assert updated["title"] == "Updated Glucose Test"
    assert updated["attachment"] is None
    assert updated["created_at"] == rec3["created_at"]
    assert updated["updated_at"] >= rec3["updated_at"]

    # Soft delete preserves historical document
    deleted = HealthRecordRepository.delete_record("rec-2", "mom-no-fam")
    assert deleted is not None
    assert deleted["is_deleted"] is True
    assert deleted["deleted_at"] is not None
    assert HealthRecordRepository.get_record("rec-2", "mom-no-fam") is None
    preserved = HealthRecordRepository.get_record(
        "rec-2", "mom-no-fam", include_deleted=True
    )
    assert preserved is not None
    assert preserved["title"] == "Iron Prescription"


def test_vitals_crud_isolation_pagination_and_soft_delete(fake_db):
    base_time = datetime.now(timezone.utc) - timedelta(days=3)

    v1 = VitalsRepository.create_vital(
        owner_uid="mom-1",
        family_id=None,
        payload=VitalCreate(
            vital_type="weight",
            numeric_value=61.5,
            unit="kg",
            recorded_at=base_time,
        ).model_dump(),
        vital_id="vit-1",
    )
    v2 = VitalsRepository.create_vital(
        owner_uid="mom-1",
        family_id="fam-1",
        payload=VitalCreate(
            vital_type="blood_pressure",
            systolic=116,
            diastolic=74,
            unit="mmHg",
            recorded_at=base_time + timedelta(days=1),
        ).model_dump(),
        vital_id="vit-2",
    )
    v3 = VitalsRepository.create_vital(
        owner_uid="mom-1",
        family_id="fam-1",
        payload=VitalCreate(
            vital_type="blood_sugar",
            numeric_value=90.0,
            unit="mg/dL",
            recorded_at=base_time + timedelta(days=2),
        ).model_dump(),
        vital_id="vit-3",
    )
    VitalsRepository.create_vital(
        owner_uid="mom-2",
        family_id="fam-2",
        payload=VitalCreate(
            vital_type="heart_rate",
            numeric_value=78.0,
            unit="bpm",
            recorded_at=base_time + timedelta(days=2),
        ).model_dump(),
        vital_id="vit-other",
    )

    assert v1["family_id"] is None
    assert VitalResponse(**v2).systolic == 116
    assert VitalResponse(**v2).diastolic == 74

    # Owner isolation
    with pytest.raises(PermissionError):
        VitalsRepository.get_vital("vit-other", "mom-1")
    with pytest.raises(PermissionError):
        VitalsRepository.update_vital("vit-other", "mom-1", {"numeric_value": 80.0})
    with pytest.raises(PermissionError):
        VitalsRepository.delete_vital("vit-other", "mom-1")

    # Pagination
    page1 = VitalsRepository.list_vitals(owner_uid="mom-1", limit=2)
    assert page1["total_count"] == 3
    assert [v["vital_id"] for v in page1["vitals"]] == ["vit-3", "vit-2"]
    assert page1["has_more"] is True

    page2 = VitalsRepository.list_vitals(
        owner_uid="mom-1", limit=2, cursor=page1["next_cursor"]
    )
    assert len(page2["vitals"]) == 1
    assert page2["vitals"][0]["vital_id"] == "vit-1"
    assert VitalListResponse(**page2).has_more is False

    # Type & date filtering
    bp_only = VitalsRepository.list_vitals(
        owner_uid="mom-1",
        vital_type="blood_pressure",
        start_at=base_time,
        end_at=base_time + timedelta(days=2),
    )
    assert bp_only["total_count"] == 1
    assert bp_only["vitals"][0]["vital_id"] == "vit-2"

    # Update rejects inconsistent merged measurement
    with pytest.raises(ValueError):
        VitalsRepository.update_vital("vit-2", "mom-1", {"systolic": 70})

    # Valid update preserves created_at
    updated = VitalsRepository.update_vital(
        "vit-3", "mom-1", {"numeric_value": 92.5, "notes": "Post-breakfast"}
    )
    assert updated is not None
    assert updated["numeric_value"] == 92.5
    assert updated["notes"] == "Post-breakfast"
    assert updated["created_at"] == v3["created_at"]

    # Soft delete preserves historical data
    deleted = VitalsRepository.delete_vital("vit-1", "mom-1")
    assert deleted is not None
    assert deleted["is_deleted"] is True
    assert VitalsRepository.get_vital("vit-1", "mom-1") is None
    preserved = VitalsRepository.get_vital("vit-1", "mom-1", include_deleted=True)
    assert preserved is not None
    assert preserved["numeric_value"] == 61.5
