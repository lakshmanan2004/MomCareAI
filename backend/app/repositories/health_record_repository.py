from datetime import date, datetime, timezone
import uuid

from app.services.firebase import get_firestore_client


class HealthRecordRepository:
    COLLECTION = "health_records"
    VALID_CATEGORIES = {
        "lab_reports",
        "ultrasound_scan_reports",
        "prescriptions",
        "doctor_visit_notes",
        "blood_test_reports",
        "other_documents",
    }
    DEFAULT_LIMIT = 20
    MAX_LIMIT = 100

    @staticmethod
    def _validate_owner_uid(owner_uid: str) -> str:
        if not owner_uid or not owner_uid.strip():
            raise ValueError("Authenticated owner_uid is required.")
        return owner_uid.strip()

    @staticmethod
    def _validate_category(category: str) -> str:
        if category not in HealthRecordRepository.VALID_CATEGORIES:
            raise ValueError("Unsupported health record category.")
        return category

    @staticmethod
    def _normalize_family_id(family_id: str | None) -> str | None:
        if family_id is None:
            return None
        stripped = family_id.strip()
        return stripped if stripped else None

    @staticmethod
    def _serialize_date(value: object) -> str:
        if isinstance(value, datetime):
            return value.date().isoformat()
        if isinstance(value, date):
            return value.isoformat()
        if isinstance(value, str):
            return value
        raise ValueError("Invalid record_date.")

    @staticmethod
    def _parse_date(value: object) -> date:
        if isinstance(value, datetime):
            return value.date()
        if isinstance(value, date):
            return value
        if isinstance(value, str):
            return date.fromisoformat(value)
        raise ValueError("Invalid record_date.")

    @staticmethod
    def _to_response(doc_id: str, data: dict) -> dict:
        return {
            "record_id": doc_id,
            "owner_uid": data["owner_uid"],
            "family_id": data.get("family_id"),
            "title": data["title"],
            "category": data["category"],
            "record_date": HealthRecordRepository._parse_date(data["record_date"]),
            "doctor_or_hospital": data.get("doctor_or_hospital", ""),
            "description": data.get("description", ""),
            "attachment": data.get("attachment"),
            "ai_analysis": data.get("ai_analysis"),
            "is_deleted": bool(data.get("is_deleted", False)),
            "deleted_at": data.get("deleted_at"),
            "created_at": data["created_at"],
            "updated_at": data["updated_at"],
        }

    @staticmethod
    def create_record(
        owner_uid: str,
        payload: dict,
        family_id: str | None = None,
        record_id: str | None = None,
    ) -> dict:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        category = HealthRecordRepository._validate_category(payload["category"])
        doc_id = (record_id or "").strip() or str(uuid.uuid4())
        now = datetime.now(timezone.utc)

        attachment = payload.get("attachment")
        if hasattr(attachment, "model_dump"):
            attachment = attachment.model_dump()

        record_data = {
            "record_id": doc_id,
            "owner_uid": uid,
            "family_id": HealthRecordRepository._normalize_family_id(family_id),
            "title": payload["title"],
            "category": category,
            "record_date": HealthRecordRepository._serialize_date(
                payload["record_date"]
            ),
            "doctor_or_hospital": payload.get("doctor_or_hospital", ""),
            "description": payload.get("description", ""),
            "attachment": attachment,
            "ai_analysis": None,
            "is_deleted": False,
            "deleted_at": None,
            "created_at": now,
            "updated_at": now,
        }

        db = get_firestore_client()
        db.collection(HealthRecordRepository.COLLECTION).document(doc_id).set(
            record_data
        )
        return HealthRecordRepository._to_response(doc_id, record_data)

    @staticmethod
    def get_record(
        record_id: str,
        owner_uid: str,
        include_deleted: bool = False,
    ) -> dict | None:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        snapshot = (
            db.collection(HealthRecordRepository.COLLECTION)
            .document(record_id)
            .get()
        )
        if not snapshot.exists:
            return None

        data = snapshot.to_dict()
        if data.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this health record.")
        if data.get("is_deleted", False) and not include_deleted:
            return None

        return HealthRecordRepository._to_response(snapshot.id, data)

    @staticmethod
    def list_records(
        owner_uid: str,
        family_id: str | None = None,
        category: str | None = None,
        start_date: date | None = None,
        end_date: date | None = None,
        limit: int = DEFAULT_LIMIT,
        cursor: str | None = None,
        include_deleted: bool = False,
    ) -> dict:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        if category is not None:
            HealthRecordRepository._validate_category(category)

        clamped_limit = max(1, min(limit, HealthRecordRepository.MAX_LIMIT))
        db = get_firestore_client()
        snapshots = (
            db.collection(HealthRecordRepository.COLLECTION)
            .where("owner_uid", "==", uid)
            .stream()
        )

        items = []
        for snapshot in snapshots:
            data = snapshot.to_dict()
            if data.get("owner_uid") != uid:
                continue
            if family_id is not None and data.get("family_id") != family_id:
                continue
            if data.get("is_deleted", False) and not include_deleted:
                continue
            if category is not None and data.get("category") != category:
                continue
            rec_date = HealthRecordRepository._parse_date(data["record_date"])
            if start_date is not None and rec_date < start_date:
                continue
            if end_date is not None and rec_date > end_date:
                continue
            items.append(HealthRecordRepository._to_response(snapshot.id, data))

        items.sort(
            key=lambda item: (item["record_date"], item["created_at"], item["record_id"]),
            reverse=True,
        )

        total_count = len(items)
        start_index = 0
        if cursor:
            for idx, item in enumerate(items):
                if item["record_id"] == cursor:
                    start_index = idx + 1
                    break

        page = items[start_index : start_index + clamped_limit]
        has_more = (start_index + clamped_limit) < total_count
        next_cursor = page[-1]["record_id"] if has_more and page else None

        return {
            "records": page,
            "total_count": total_count,
            "next_cursor": next_cursor,
            "has_more": has_more,
        }

    @staticmethod
    def update_record(
        record_id: str,
        owner_uid: str,
        update_data: dict,
        clear_attachment: bool = False,
    ) -> dict | None:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(HealthRecordRepository.COLLECTION).document(record_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return None

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this health record.")
        if existing.get("is_deleted", False):
            return None

        updates: dict = {"updated_at": datetime.now(timezone.utc)}
        if "title" in update_data and update_data["title"] is not None:
            updates["title"] = update_data["title"]
        if "category" in update_data and update_data["category"] is not None:
            updates["category"] = HealthRecordRepository._validate_category(
                update_data["category"]
            )
        if "record_date" in update_data and update_data["record_date"] is not None:
            updates["record_date"] = HealthRecordRepository._serialize_date(
                update_data["record_date"]
            )
        if (
            "doctor_or_hospital" in update_data
            and update_data["doctor_or_hospital"] is not None
        ):
            updates["doctor_or_hospital"] = update_data["doctor_or_hospital"]
        if "description" in update_data and update_data["description"] is not None:
            updates["description"] = update_data["description"]
        if clear_attachment:
            updates["attachment"] = None
            updates["ai_analysis"] = None
        elif "attachment" in update_data and update_data["attachment"] is not None:
            attachment = update_data["attachment"]
            if hasattr(attachment, "model_dump"):
                attachment = attachment.model_dump()
            updates["attachment"] = attachment
            updates["ai_analysis"] = None

        doc_ref.update(updates)
        merged = {**existing, **updates}
        return HealthRecordRepository._to_response(record_id, merged)

    @staticmethod
    def save_ai_analysis(
        record_id: str,
        owner_uid: str,
        analysis: dict,
    ) -> dict | None:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(HealthRecordRepository.COLLECTION).document(record_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return None

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this health record.")
        if existing.get("is_deleted", False):
            return None

        now = datetime.now(timezone.utc)
        updates = {
            "ai_analysis": analysis,
            "updated_at": now,
        }
        doc_ref.update(updates)
        merged = {**existing, **updates}
        return HealthRecordRepository._to_response(record_id, merged)

    @staticmethod
    def delete_record(record_id: str, owner_uid: str) -> dict | None:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(HealthRecordRepository.COLLECTION).document(record_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return None

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this health record.")
        if existing.get("is_deleted", False):
            return None

        now = datetime.now(timezone.utc)
        updates = {
            "is_deleted": True,
            "deleted_at": now,
            "updated_at": now,
        }
        doc_ref.update(updates)
        merged = {**existing, **updates}
        return HealthRecordRepository._to_response(record_id, merged)

    @staticmethod
    def hard_delete_record(record_id: str, owner_uid: str) -> bool:
        uid = HealthRecordRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(HealthRecordRepository.COLLECTION).document(record_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return False

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this health record.")
        doc_ref.delete()
        return True
