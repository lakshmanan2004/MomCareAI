from datetime import datetime

from fastapi import HTTPException, status

from app.repositories.vitals_repository import VitalsRepository
from app.schemas.vitals import VitalCreate, VitalUpdate


class VitalsService:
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
                detail="Only Mom can access personal vital measurements.",
            )
        return uid

    @staticmethod
    def _validate_vital_id(vital_id: str) -> str:
        cleaned = (vital_id or "").strip()
        if not cleaned or "/" in cleaned or ".." in cleaned or len(cleaned) > 120:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid vital ID.",
            )
        return cleaned

    @staticmethod
    def create_vital(current_user: dict, request: VitalCreate) -> dict:
        uid = VitalsService._validate_mom_context(current_user)
        try:
            return VitalsRepository.create_vital(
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
    def get_vital(vital_id: str, current_user: dict) -> dict:
        uid = VitalsService._validate_mom_context(current_user)
        cleaned_id = VitalsService._validate_vital_id(vital_id)
        try:
            vital = VitalsRepository.get_vital(
                vital_id=cleaned_id,
                owner_uid=uid,
            )
        except PermissionError as exc:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=str(exc),
            ) from exc

        if vital is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Vital reading not found.",
            )
        return vital

    @staticmethod
    def list_vitals(
        current_user: dict,
        vital_type: str | None = None,
        start_at: datetime | None = None,
        end_at: datetime | None = None,
        limit: int = 20,
        cursor: str | None = None,
    ) -> dict:
        uid = VitalsService._validate_mom_context(current_user)
        if start_at is not None and end_at is not None and start_at > end_at:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="start_at cannot be after end_at.",
            )
        try:
            return VitalsRepository.list_vitals(
                owner_uid=uid,
                vital_type=vital_type,
                start_at=start_at,
                end_at=end_at,
                limit=limit,
                cursor=cursor,
            )
        except ValueError as exc:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=str(exc),
            ) from exc

    @staticmethod
    def update_vital(
        vital_id: str,
        current_user: dict,
        request: VitalUpdate,
    ) -> dict:
        uid = VitalsService._validate_mom_context(current_user)
        cleaned_id = VitalsService._validate_vital_id(vital_id)
        update_data = request.model_dump(exclude_none=True)
        try:
            updated = VitalsRepository.update_vital(
                vital_id=cleaned_id,
                owner_uid=uid,
                update_data=update_data,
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
                detail="Vital reading not found.",
            )
        return updated

    @staticmethod
    def delete_vital(vital_id: str, current_user: dict) -> dict:
        uid = VitalsService._validate_mom_context(current_user)
        cleaned_id = VitalsService._validate_vital_id(vital_id)
        try:
            deleted = VitalsRepository.delete_vital(
                vital_id=cleaned_id,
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
                detail="Vital reading not found.",
            )
        return deleted
