from datetime import datetime

from fastapi import APIRouter, Depends, Query, status

from app.core.security import require_role
from app.schemas.vitals import (
    VitalCreate,
    VitalListResponse,
    VitalType,
    VitalUpdate,
)
from app.services.vitals_service import VitalsService


router = APIRouter(
    prefix="/vitals",
    tags=["Health Vitals"],
)


@router.post(
    "",
    status_code=status.HTTP_201_CREATED,
)
async def create_vital(
    request: VitalCreate,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Vital reading recorded successfully.",
        "vital": VitalsService.create_vital(current_user, request),
    }


@router.get(
    "",
    response_model=VitalListResponse,
)
async def list_vitals(
    vital_type: VitalType | None = Query(default=None),
    start_at: datetime | None = Query(default=None),
    end_at: datetime | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=100),
    cursor: str | None = Query(default=None),
    current_user: dict = Depends(require_role("mom")),
):
    result = VitalsService.list_vitals(
        current_user=current_user,
        vital_type=vital_type,
        start_at=start_at,
        end_at=end_at,
        limit=limit,
        cursor=cursor,
    )
    return {
        "success": True,
        **result,
    }


@router.get("/{vital_id}")
async def get_vital(
    vital_id: str,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "vital": VitalsService.get_vital(vital_id, current_user),
    }


@router.patch("/{vital_id}")
async def update_vital(
    vital_id: str,
    request: VitalUpdate,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Vital reading updated successfully.",
        "vital": VitalsService.update_vital(
            vital_id,
            current_user,
            request,
        ),
    }


@router.delete("/{vital_id}")
async def delete_vital(
    vital_id: str,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Vital reading deleted successfully.",
        "vital": VitalsService.delete_vital(vital_id, current_user),
    }
