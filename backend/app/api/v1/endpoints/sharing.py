from fastapi import APIRouter, Depends

from app.core.security import require_role
from app.schemas.sharing import SharingPermissionsUpdate
from app.services.sharing_service import SharingService


router = APIRouter(
    prefix="/families",
    tags=["Family Sharing"],
)


@router.get("/{family_id}/sharing")
async def get_sharing_permissions(
    family_id: str,
    current_user: dict = Depends(
        require_role("mom", "dad")
    ),
):
    return {
        "success": True,
        "permissions": SharingService.get_permissions(
            family_id,
            current_user,
        ),
    }


@router.patch("/{family_id}/sharing")
async def update_sharing_permissions(
    family_id: str,
    request: SharingPermissionsUpdate,
    current_user: dict = Depends(
        require_role("mom")
    ),
):
    return {
        "success": True,
        "message": "Sharing permissions updated successfully.",
        "permissions": SharingService.update_permissions(
            family_id,
            current_user,
            request,
        ),
    }