from datetime import datetime, timezone
import uuid

from app.schemas.vitals import validate_vital_measurement
from app.services.firebase import get_firestore_client


class VitalsRepository:
    COLLECTION = "health_vitals"
    VALID_TYPES = {
        "weight",
        "blood_pressure",
        "blood_sugar",
        "heart_rate",
        "temperature",
        "other",
    }
    DEFAULT_LIMIT = 20
    MAX_LIMIT = 100

    @staticmethod
    def _validate_owner_uid(owner_uid: str) -> str:
        if not owner_uid or not owner_uid.strip():
            raise ValueError("Authenticated owner_uid is required.")
        return owner_uid.strip()

    @staticmethod
    def _validate_type(vital_type: str) -> str:
        if vital_type not in VitalsRepository.VALID_TYPES:
            raise ValueError("Unsupported vital_type.")
        return vital_type

    @staticmethod
    def _normalize_family_id(family_id: str | None) -> str | None:
        if family_id is None:
            return None
        stripped = family_id.strip()
        return stripped if stripped else None

    @staticmethod
    def _parse_datetime(value: object) -> datetime:
        if isinstance(value, datetime):
            if value.tzinfo is None:
                return value.replace(tzinfo=timezone.utc)
            return value.astimezone(timezone.utc)
        if isinstance(value, str):
            parsed = datetime.fromisoformat(value)
            if parsed.tzinfo is None:
                return parsed.replace(tzinfo=timezone.utc)
            return parsed.astimezone(timezone.utc)
        raise ValueError("Invalid datetime value.")

    @staticmethod
    def _to_response(doc_id: str, data: dict) -> dict:
        return {
            "vital_id": doc_id,
            "owner_uid": data["owner_uid"],
            "family_id": data.get("family_id"),
            "vital_type": data["vital_type"],
            "numeric_value": data.get("numeric_value"),
            "systolic": data.get("systolic"),
            "diastolic": data.get("diastolic"),
            "text_value": data.get("text_value"),
            "unit": data.get("unit", ""),
            "recorded_at": VitalsRepository._parse_datetime(data["recorded_at"]),
            "notes": data.get("notes", ""),
            "is_deleted": bool(data.get("is_deleted", False)),
            "deleted_at": data.get("deleted_at"),
            "created_at": data["created_at"],
            "updated_at": data["updated_at"],
        }

    @staticmethod
    def create_vital(
        owner_uid: str,
        payload: dict,
        family_id: str | None = None,
        vital_id: str | None = None,
    ) -> dict:
        uid = VitalsRepository._validate_owner_uid(owner_uid)
        vital_type = VitalsRepository._validate_type(payload["vital_type"])
        validate_vital_measurement(
            vital_type=vital_type,
            unit=payload.get("unit", ""),
            numeric_value=payload.get("numeric_value"),
            systolic=payload.get("systolic"),
            diastolic=payload.get("diastolic"),
            text_value=payload.get("text_value"),
        )

        doc_id = (vital_id or "").strip() or str(uuid.uuid4())
        now = datetime.now(timezone.utc)
        recorded_at = VitalsRepository._parse_datetime(payload["recorded_at"])

        vital_data = {
            "vital_id": doc_id,
            "owner_uid": uid,
            "family_id": VitalsRepository._normalize_family_id(family_id),
            "vital_type": vital_type,
            "numeric_value": payload.get("numeric_value"),
            "systolic": payload.get("systolic"),
            "diastolic": payload.get("diastolic"),
            "text_value": payload.get("text_value"),
            "unit": payload.get("unit", ""),
            "recorded_at": recorded_at,
            "notes": payload.get("notes", ""),
            "is_deleted": False,
            "deleted_at": None,
            "created_at": now,
            "updated_at": now,
        }

        db = get_firestore_client()
        db.collection(VitalsRepository.COLLECTION).document(doc_id).set(vital_data)
        return VitalsRepository._to_response(doc_id, vital_data)

    @staticmethod
    def get_vital(
        vital_id: str,
        owner_uid: str,
        include_deleted: bool = False,
    ) -> dict | None:
        uid = VitalsRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        snapshot = (
            db.collection(VitalsRepository.COLLECTION).document(vital_id).get()
        )
        if not snapshot.exists:
            return None

        data = snapshot.to_dict()
        if data.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this vital measurement.")
        if data.get("is_deleted", False) and not include_deleted:
            return None

        return VitalsRepository._to_response(snapshot.id, data)

    @staticmethod
    def list_vitals(
        owner_uid: str,
        vital_type: str | None = None,
        start_at: datetime | None = None,
        end_at: datetime | None = None,
        limit: int = DEFAULT_LIMIT,
        cursor: str | None = None,
        include_deleted: bool = False,
    ) -> dict:
        uid = VitalsRepository._validate_owner_uid(owner_uid)
        if vital_type is not None:
            VitalsRepository._validate_type(vital_type)

        start_utc = (
            VitalsRepository._parse_datetime(start_at)
            if start_at is not None
            else None
        )
        end_utc = (
            VitalsRepository._parse_datetime(end_at) if end_at is not None else None
        )

        clamped_limit = max(1, min(limit, VitalsRepository.MAX_LIMIT))
        db = get_firestore_client()
        snapshots = (
            db.collection(VitalsRepository.COLLECTION)
            .where("owner_uid", "==", uid)
            .stream()
        )

        items = []
        for snapshot in snapshots:
            data = snapshot.to_dict()
            if data.get("owner_uid") != uid:
                continue
            if data.get("is_deleted", False) and not include_deleted:
                continue
            if vital_type is not None and data.get("vital_type") != vital_type:
                continue
            recorded_at = VitalsRepository._parse_datetime(data["recorded_at"])
            if start_utc is not None and recorded_at < start_utc:
                continue
            if end_utc is not None and recorded_at > end_utc:
                continue
            items.append(VitalsRepository._to_response(snapshot.id, data))

        items.sort(
            key=lambda item: (item["recorded_at"], item["created_at"], item["vital_id"]),
            reverse=True,
        )

        total_count = len(items)
        start_index = 0
        if cursor:
            for idx, item in enumerate(items):
                if item["vital_id"] == cursor:
                    start_index = idx + 1
                    break

        page = items[start_index : start_index + clamped_limit]
        has_more = (start_index + clamped_limit) < total_count
        next_cursor = page[-1]["vital_id"] if has_more and page else None

        return {
            "vitals": page,
            "total_count": total_count,
            "next_cursor": next_cursor,
            "has_more": has_more,
        }

    @staticmethod
    def update_vital(
        vital_id: str,
        owner_uid: str,
        update_data: dict,
    ) -> dict | None:
        uid = VitalsRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(VitalsRepository.COLLECTION).document(vital_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return None

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this vital measurement.")
        if existing.get("is_deleted", False):
            return None

        updates: dict = {"updated_at": datetime.now(timezone.utc)}
        for field in (
            "vital_type",
            "numeric_value",
            "systolic",
            "diastolic",
            "text_value",
            "unit",
            "notes",
        ):
            if field in update_data and update_data[field] is not None:
                updates[field] = update_data[field]

        if "recorded_at" in update_data and update_data["recorded_at"] is not None:
            updates["recorded_at"] = VitalsRepository._parse_datetime(
                update_data["recorded_at"]
            )

        merged = {**existing, **updates}
        VitalsRepository._validate_type(merged["vital_type"])
        validate_vital_measurement(
            vital_type=merged["vital_type"],
            unit=merged.get("unit", ""),
            numeric_value=merged.get("numeric_value"),
            systolic=merged.get("systolic"),
            diastolic=merged.get("diastolic"),
            text_value=merged.get("text_value"),
        )

        doc_ref.update(updates)
        return VitalsRepository._to_response(vital_id, merged)

    @staticmethod
    def delete_vital(vital_id: str, owner_uid: str) -> dict | None:
        uid = VitalsRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(VitalsRepository.COLLECTION).document(vital_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return None

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this vital measurement.")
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
        return VitalsRepository._to_response(vital_id, merged)

    @staticmethod
    def hard_delete_vital(vital_id: str, owner_uid: str) -> bool:
        uid = VitalsRepository._validate_owner_uid(owner_uid)
        db = get_firestore_client()
        doc_ref = db.collection(VitalsRepository.COLLECTION).document(vital_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return False

        existing = snapshot.to_dict()
        if existing.get("owner_uid") != uid:
            raise PermissionError("You do not have access to this vital measurement.")
        doc_ref.delete()
        return True
