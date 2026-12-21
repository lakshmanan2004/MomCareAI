from datetime import date
import os
import re
import uuid

from fastapi import HTTPException, UploadFile, status

from app.repositories.health_record_repository import HealthRecordRepository
from app.repositories.family_repository import FamilyRepository
from app.schemas.health_records import (
    AttachmentMetadata,
    HealthRecordCreate,
    HealthRecordUpdate,
    MAX_ATTACHMENT_BYTES,
)
from app.services.storage_service import (
    StorageConfigurationError,
    StorageNotFoundError,
    StorageService,
    StorageTimeoutError,
    StorageUpstreamError,
)
from app.services.sharing_service import SharingService


_MIME_TO_FORMAT = {
    "application/pdf": "PDF",
    "image/jpeg": "JPEG",
    "image/jpg": "JPEG",
    "image/png": "PNG",
    "image/webp": "WEBP",
}

_FORMAT_SPECS = {
    "PDF": ("application/pdf", "pdf"),
    "JPEG": ("image/jpeg", "jpg"),
    "PNG": ("image/png", "png"),
    "WEBP": ("image/webp", "webp"),
}


class HealthRecordService:
    @staticmethod
    def _resolve_dad_shared_owner(current_user: dict) -> tuple[str, str]:
        uid = (current_user.get("uid") or "").strip()
        family_id = (current_user.get("family_id") or "").strip()
        if not uid or current_user.get("role") != "dad" or not family_id:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Shared health records are unavailable for this account.",
            )

        family = SharingService.verify_family_membership(family_id, uid)
        mom_uid = (family.get("mom_uid") or "").strip()
        if (
            family.get("dad_uid") != uid
            or not mom_uid
            or family.get("mom_account_status", "active") != "active"
        ):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Shared health records are unavailable for this account.",
            )

        permissions = SharingService.get_permissions(family_id, current_user)
        if not permissions.get("health_records", False):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Mom has not allowed health record sharing.",
            )
        return family_id, mom_uid

    @staticmethod
    def get_readable_record(record_id: str, current_user: dict) -> dict:
        if current_user.get("role") == "mom":
            return HealthRecordService.get_record(record_id, current_user)
        family_id, mom_uid = HealthRecordService._resolve_dad_shared_owner(
            current_user
        )
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        record = HealthRecordRepository.get_record(cleaned_id, mom_uid)
        if record is None or record.get("family_id") != family_id:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Shared health record not found.",
            )
        return record

    @staticmethod
    def _validate_mom_context(current_user: dict) -> str:
        uid = (current_user.get("uid") or "").strip()
        if not uid:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authenticated user is required.",
            )
        if current_user.get("role") != "mom":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only Mom can access personal health records.",
            )
        return uid

    @staticmethod
    def _validate_record_id(record_id: str) -> str:
        cleaned = (record_id or "").strip()
        if not cleaned or "/" in cleaned or ".." in cleaned or len(cleaned) > 120:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid health record ID.",
            )
        return cleaned

    @staticmethod
    def _has_owned_attachment_prefix(
        owner_uid: str | None,
        record_id: str,
        storage_path: str | None,
    ) -> bool:
        if not owner_uid or not record_id or not storage_path:
            return False
        expected_prefix = f"health_records/{owner_uid}/{record_id}/"
        return storage_path.startswith(expected_prefix)

    @staticmethod
    def create_record(current_user: dict, request: HealthRecordCreate) -> dict:
        uid = HealthRecordService._validate_mom_context(current_user)
        if request.attachment is not None and request.attachment.storage_path is not None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="attachment.storage_path is managed by the server; use the attachment upload endpoint.",
            )
        try:
            return HealthRecordRepository.create_record(
                owner_uid=uid,
                family_id=current_user.get("family_id"),
                payload=request.model_dump(),
            )
        except ValueError as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=str(exc),
            ) from exc

    @staticmethod
    def get_record(record_id: str, current_user: dict) -> dict:
        uid = HealthRecordService._validate_mom_context(current_user)
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        try:
            record = HealthRecordRepository.get_record(
                record_id=cleaned_id,
                owner_uid=uid,
            )
        except PermissionError as exc:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=str(exc),
            ) from exc

        if record is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record not found.",
            )
        return record

    @staticmethod
    def list_records(
        current_user: dict,
        category: str | None = None,
        start_date: date | None = None,
        end_date: date | None = None,
        limit: int = 20,
        cursor: str | None = None,
    ) -> dict:
        role = current_user.get("role")
        family_id = None
        if role == "mom":
            uid = HealthRecordService._validate_mom_context(current_user)
        elif role == "dad":
            family_id, uid = HealthRecordService._resolve_dad_shared_owner(
                current_user
            )
        else:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only family members can access shared health records.",
            )
        if start_date is not None and end_date is not None and start_date > end_date:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="start_date cannot be after end_date.",
            )
        try:
            result = HealthRecordRepository.list_records(
                owner_uid=uid,
                family_id=family_id,
                category=category,
                start_date=start_date,
                end_date=end_date,
                limit=limit,
                cursor=cursor,
            )
            if role == "dad":
                result["records"] = [
                    {**record, "owner_uid": None, "family_id": None}
                    for record in result["records"]
                ]
            return result
        except ValueError as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=str(exc),
            ) from exc

    @staticmethod
    def update_record(
        record_id: str,
        current_user: dict,
        request: HealthRecordUpdate,
    ) -> dict:
        uid = HealthRecordService._validate_mom_context(current_user)
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        if request.attachment is not None and request.attachment.storage_path is not None:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="attachment.storage_path is managed by the server; use the attachment upload endpoint.",
            )
        update_data = request.model_dump(exclude={"clear_attachment"}, exclude_none=True)
        try:
            updated = HealthRecordRepository.update_record(
                record_id=cleaned_id,
                owner_uid=uid,
                update_data=update_data,
                clear_attachment=request.clear_attachment,
            )
        except PermissionError as exc:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=str(exc),
            ) from exc
        except ValueError as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=str(exc),
            ) from exc

        if updated is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record not found.",
            )
        return updated

    @staticmethod
    def _detect_allowed_format(data: bytes) -> str:
        if data.startswith(b"%PDF-"):
            return "PDF"
        if data.startswith(b"\xff\xd8\xff"):
            return "JPEG"
        if data.startswith(b"\x89PNG\r\n\x1a\n"):
            return "PNG"
        if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
            return "WEBP"
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Unsupported or invalid file signature. Allowed formats: PDF, JPEG, PNG, WebP.",
        )

    @staticmethod
    def _sanitize_filename(raw_name: str | None, fallback_ext: str) -> str:
        base = os.path.basename((raw_name or "").strip())
        cleaned = re.sub(r"[^A-Za-z0-9._-]", "_", base).strip("._")
        if not cleaned:
            return f"attachment.{fallback_ext}"
        return cleaned[:255]

    @staticmethod
    def _map_storage_error(exc: Exception) -> HTTPException:
        if isinstance(exc, StorageConfigurationError):
            return HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Attachment storage is not configured.",
            )
        if isinstance(exc, StorageNotFoundError):
            return HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Attachment file not found.",
            )
        if isinstance(exc, StorageTimeoutError):
            return HTTPException(
                status_code=status.HTTP_504_GATEWAY_TIMEOUT,
                detail="Attachment storage request timed out.",
            )
        return HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Attachment storage service error.",
        )

    @staticmethod
    async def upload_attachment(
        record_id: str,
        current_user: dict,
        file: UploadFile,
    ) -> dict:
        uid = HealthRecordService._validate_mom_context(current_user)
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        existing = HealthRecordService.get_record(cleaned_id, current_user)

        chunks: list[bytes] = []
        total_size = 0
        chunk_size = 64 * 1024
        while True:
            chunk = await file.read(chunk_size)
            if not chunk:
                break
            total_size += len(chunk)
            if total_size > MAX_ATTACHMENT_BYTES:
                raise HTTPException(
                    status_code=status.HTTP_413_CONTENT_TOO_LARGE,
                    detail="Attachment exceeds the 20 MB maximum size limit.",
                )
            chunks.append(chunk)

        if total_size == 0:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Attachment file cannot be empty.",
            )

        content = b"".join(chunks)
        detected_format = HealthRecordService._detect_allowed_format(content)
        content_type, ext = _FORMAT_SPECS[detected_format]

        declared_mime = (file.content_type or "").strip().lower().split(";")[0]
        if declared_mime and declared_mime != "application/octet-stream":
            expected_format = _MIME_TO_FORMAT.get(declared_mime)
            if expected_format != detected_format:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Declared file content type does not match actual file signature.",
                )

        safe_filename = HealthRecordService._sanitize_filename(file.filename, ext)
        storage_path = f"health_records/{uid}/{cleaned_id}/{uuid.uuid4()}.{ext}"

        try:
            StorageService.upload_attachment(
                storage_path=storage_path,
                content=content,
                content_type=content_type,
            )
        except (
            StorageConfigurationError,
            StorageTimeoutError,
            StorageUpstreamError,
        ) as exc:
            raise HealthRecordService._map_storage_error(exc) from exc

        metadata = AttachmentMetadata(
            file_name=safe_filename,
            file_type=detected_format,
            content_type=content_type,
            size_bytes=total_size,
            storage_path=storage_path,
        )
        updated = HealthRecordRepository.update_record(
            record_id=cleaned_id,
            owner_uid=uid,
            update_data={"attachment": metadata},
        )

        old_attachment = existing.get("attachment") or {}
        old_path = old_attachment.get("storage_path")
        if (
            old_path
            and old_path != storage_path
            and HealthRecordService._has_owned_attachment_prefix(uid, cleaned_id, old_path)
        ):
            try:
                StorageService.delete_attachment(old_path)
            except Exception:
                # Keep the newly uploaded attachment even if old object cleanup fails.
                pass

        return updated

    @staticmethod
    def download_attachment(
        record_id: str,
        current_user: dict,
    ) -> tuple[bytes, str, str]:
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        record = HealthRecordService.get_readable_record(cleaned_id, current_user)
        attachment = record.get("attachment")
        if not isinstance(attachment, dict) or not attachment.get("storage_path"):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record does not have an attachment.",
            )

        storage_path = attachment["storage_path"]
        if not HealthRecordService._has_owned_attachment_prefix(
            record.get("owner_uid"), cleaned_id, storage_path
        ):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Attachment is not authorized for this health record.",
            )
        try:
            content = StorageService.download_attachment(storage_path)
        except (
            StorageConfigurationError,
            StorageNotFoundError,
            StorageTimeoutError,
            StorageUpstreamError,
        ) as exc:
            raise HealthRecordService._map_storage_error(exc) from exc

        file_type = attachment.get("file_type", "PDF")
        default_mime, default_ext = _FORMAT_SPECS.get(
            file_type, ("application/octet-stream", "bin")
        )
        content_type = attachment.get("content_type") or default_mime
        safe_name = HealthRecordService._sanitize_filename(
            attachment.get("file_name"), default_ext
        )
        return content, content_type, safe_name

    @staticmethod
    def remove_attachment(record_id: str, current_user: dict) -> dict:
        uid = HealthRecordService._validate_mom_context(current_user)
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        record = HealthRecordService.get_record(cleaned_id, current_user)
        attachment = record.get("attachment")
        if not isinstance(attachment, dict):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record does not have an attachment.",
            )

        storage_path = attachment.get("storage_path")
        if storage_path:
            if not HealthRecordService._has_owned_attachment_prefix(
                uid, cleaned_id, storage_path
            ):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Attachment is not authorized for this health record.",
                )
            try:
                StorageService.delete_attachment(storage_path)
            except (
                StorageConfigurationError,
                StorageTimeoutError,
                StorageUpstreamError,
            ) as exc:
                raise HealthRecordService._map_storage_error(exc) from exc

        updated = HealthRecordRepository.update_record(
            record_id=cleaned_id,
            owner_uid=uid,
            update_data={},
            clear_attachment=True,
        )
        if updated is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record not found.",
            )
        return updated

    @staticmethod
    def delete_record(record_id: str, current_user: dict) -> dict:
        uid = HealthRecordService._validate_mom_context(current_user)
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        existing = HealthRecordService.get_record(cleaned_id, current_user)
        attachment = existing.get("attachment")
        storage_path = attachment.get("storage_path") if isinstance(attachment, dict) else None
        try:
            deleted = HealthRecordRepository.delete_record(
                record_id=cleaned_id,
                owner_uid=uid,
            )
        except PermissionError as exc:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=str(exc),
            ) from exc

        if deleted is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record not found.",
            )

        if storage_path and HealthRecordService._has_owned_attachment_prefix(
            uid, cleaned_id, storage_path
        ):
            try:
                StorageService.delete_attachment(storage_path)
            except (
                StorageConfigurationError,
                StorageTimeoutError,
                StorageUpstreamError,
            ) as exc:
                raise HealthRecordService._map_storage_error(exc) from exc

        return deleted

    @staticmethod
    def analyze_record(
        record_id: str,
        current_user: dict,
        language: str = "en",
        force: bool = False,
    ) -> dict:
        from app.services.ai_service import AIService

        uid = HealthRecordService._validate_mom_context(current_user)
        cleaned_id = HealthRecordService._validate_record_id(record_id)
        record = HealthRecordService.get_record(cleaned_id, current_user)
        normalized_lang = "ta" if language == "ta" else "en"

        existing_analysis = record.get("ai_analysis")
        if (
            not force
            and isinstance(existing_analysis, dict)
            and existing_analysis.get("summary")
            and existing_analysis.get("language", "en") == normalized_lang
        ):
            return {
                "cached": True,
                "analysis": existing_analysis,
                "record": record,
            }

        attachment = record.get("attachment")
        file_bytes: bytes | None = None
        mime_type: str | None = None
        if isinstance(attachment, dict) and attachment.get("storage_path"):
            storage_path = attachment["storage_path"]
            if not HealthRecordService._has_owned_attachment_prefix(
                uid, cleaned_id, storage_path
            ):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Attachment is not authorized for this health record.",
                )
            try:
                file_bytes = StorageService.download_attachment(storage_path)
            except (
                StorageNotFoundError,
                StorageConfigurationError,
                StorageTimeoutError,
                StorageUpstreamError,
            ) as exc:
                raise HealthRecordService._map_storage_error(exc) from exc

            file_type = attachment.get("file_type", "PDF")
            default_mime, _ = _FORMAT_SPECS.get(file_type, ("application/pdf", "pdf"))
            mime_type = attachment.get("content_type") or default_mime
            if mime_type == "image/jpg":
                mime_type = "image/jpeg"
            if mime_type not in {
                "application/pdf",
                "image/jpeg",
                "image/png",
                "image/webp",
            }:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Only PDF, JPEG, PNG, and WEBP attachments can be analyzed.",
                )
            if len(file_bytes) > MAX_ATTACHMENT_BYTES:
                raise HTTPException(
                    status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
                    detail="Attachment exceeds the maximum size for AI analysis.",
                )
        elif not str(record.get("description") or "").strip():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Attach a report file or add description notes before analyzing.",
            )

        _, pregnancy_context = AIService.get_verified_pregnancy_context(uid, "mom")
        analysis = AIService.analyze_health_record_document(
            record_title=str(record.get("title") or ""),
            category=str(record.get("category") or "other_documents"),
            record_date=str(record.get("record_date") or ""),
            doctor_or_hospital=str(record.get("doctor_or_hospital") or ""),
            description=str(record.get("description") or ""),
            file_bytes=file_bytes,
            mime_type=mime_type,
            language=normalized_lang,
            pregnancy_context=pregnancy_context,
        )

        updated = HealthRecordRepository.save_ai_analysis(
            record_id=cleaned_id,
            owner_uid=uid,
            analysis=analysis,
        )
        if updated is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Health record not found.",
            )

        return {
            "cached": False,
            "analysis": analysis,
            "record": updated,
        }
