from fastapi import APIRouter, Depends, Query

from app.core.security import require_role
from app.schemas.pregnancy import (
    PregnancyProfileCreate,
    PregnancyProfileUpdate,
    PregnancyProfileResponseWrapper,
)
from app.services.pregnancy_service import PregnancyService
from app.schemas.pregnancy import PregnancyProfileResponse

router = APIRouter(
    prefix="/families",
    tags=["Pregnancy Profile"],
)


@router.post("/{family_id}/pregnancy")
async def create_pregnancy_profile(
    family_id: str,
    request: PregnancyProfileCreate,
    utc_offset: int = Query(0, ge=-720, le=840),
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Pregnancy profile created successfully.",
        "profile": PregnancyService.create_profile(
            family_id,
            current_user,
            request,
            offset=utc_offset,
        ),
    }


@router.get(
    "/{family_id}/pregnancy",
    response_model=PregnancyProfileResponseWrapper,
)
async def get_pregnancy_profile(
    family_id: str,
    utc_offset: int = Query(0, ge=-720, le=840),
    current_user: dict = Depends(
        require_role("mom", "dad")
    ),
):
    return {
        "success": True,
        "profile": PregnancyService.get_profile(
            family_id,
            current_user,
            offset=utc_offset,
        ),
    }


@router.patch("/{family_id}/pregnancy")
async def update_pregnancy_profile(
    family_id: str,
    request: PregnancyProfileUpdate,
    utc_offset: int = Query(0, ge=-720, le=840),
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Pregnancy profile updated successfully.",
        "profile": PregnancyService.update_profile(
            family_id,
            current_user,
            request,
            offset=utc_offset,
        ),
    }