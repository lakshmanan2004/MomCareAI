
import time

from app.services.storage_service import StorageService, StorageNotFoundError
from fastapi import File, UploadFile, Response, APIRouter, Depends, HTTPException, Query, status

from app.schemas.pregnancy import DeliveryConfirmation
from app.services.dashboard_service import dashboard
from app.services.pregnancy_service import PregnancyService
from app.core.security import require_role, get_authenticated_token, get_current_user, get_deletion_user
from app.schemas.user import (
    UserProfileCreate,
    UserProfileResponse,
    UserProfileUpdate,
)
from app.schemas.privacy import PrivacyPreferences, PrivacyPreferencesUpdate
from app.repositories.user_repository import UserRepository
from app.services.user_service import UserService

router = APIRouter(
    prefix="/users",
    tags=["User Profiles"],
)


@router.post(
    "/profile",
    response_model=UserProfileResponse,
)
async def create_profile(
    profile: UserProfileCreate,
    current_user: dict = Depends(get_authenticated_token),
):
    return UserService.create_profile(
        uid=current_user["uid"],
        email=current_user.get("email"),
        profile=profile,
    )


@router.get(
    "/profile",
    response_model=UserProfileResponse,
)
async def get_profile(
    current_user: dict = Depends(get_current_user),
):
    return UserService.get_profile(
        uid=current_user["uid"]
    )


@router.patch(
    "/profile",
    response_model=UserProfileResponse,
)
async def update_profile(
    profile: UserProfileUpdate,
    current_user: dict = Depends(get_current_user),
):
    return UserService.update_profile(
        uid=current_user["uid"],
        profile=profile,
    )


@router.get("/privacy-preferences", response_model=PrivacyPreferences)
async def get_privacy_preferences(
    current_user: dict = Depends(get_current_user),
):
    profile = UserRepository.get_user(current_user["uid"]) or {}
    return profile.get("privacy_preferences") or PrivacyPreferences().model_dump()


@router.patch("/privacy-preferences", response_model=PrivacyPreferences)
async def update_privacy_preferences(
    request: PrivacyPreferencesUpdate,
    current_user: dict = Depends(get_current_user),
):
    profile = UserRepository.get_user(current_user["uid"])
    if not profile:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User profile not found.")
    current = PrivacyPreferences.model_validate(
        profile.get("privacy_preferences") or {}
    ).model_dump()
    current.update(request.model_dump(exclude_unset=True, exclude_none=True))
    updated = UserRepository.update_user(
        current_user["uid"], {"privacy_preferences": current}
    )
    return updated["privacy_preferences"]


@router.delete("/account")
async def delete_account(
    current_user: dict = Depends(get_current_user),
):
    auth_time = current_user.get("auth_time")
    now = time.time()
    if (
        not isinstance(auth_time, (int, float))
        or auth_time > now + 30
        or now - auth_time > 300
    ):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Please sign in again before deleting your account.",
        )
    return UserService.delete_account(
        uid=current_user["uid"]
    )


@router.get("/account/deletion-status")
async def get_account_deletion_status(
    current_user: dict = Depends(get_current_user),
):
    return {
        "success": True,
        "deletion_request": UserService.get_deletion_status(
            uid=current_user["uid"]
        ),
    }


@router.post("/account/deletion/retry")
async def retry_account_deletion(
    current_user: dict = Depends(get_deletion_user),
):
    auth_time = current_user.get("auth_time")
    now = time.time()
    if (
        not isinstance(auth_time, (int, float))
        or auth_time > now + 30
        or now - auth_time > 300
    ):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Please sign in again before retrying account deletion.",
        )
    return UserService.delete_account(uid=current_user["uid"])


@router.get("/mom/dashboard")
def mom_dashboard(response: Response, current_user: dict = Depends(require_role("mom")),
                  utc_offset: int = Query(0, ge=-720, le=840), authorize_only: bool = False):
    response.headers["Cache-Control"] = "no-store"
    return {"success": True} if authorize_only else dashboard(current_user, utc_offset)


@router.get("/dad/dashboard")
def dad_dashboard(response: Response, current_user: dict = Depends(require_role("dad")),
                  utc_offset: int = Query(0, ge=-720, le=840), authorize_only: bool = False):
    response.headers["Cache-Control"] = "no-store"
    return {"success": True} if authorize_only else dashboard(current_user, utc_offset)


@router.post("/delivery")
async def confirm_delivery(
    request: DeliveryConfirmation,
    utc_offset: int = Query(0, ge=-720, le=840),
    current_user: dict = Depends(require_role("mom")),
):
    return PregnancyService.confirm_delivery(current_user["uid"], request, utc_offset)


@router.delete("/delivery")
async def clear_delivery(
    current_user: dict = Depends(require_role("mom")),
):
    return PregnancyService.clear_delivery(current_user["uid"])


@router.post("/profile/photo")
async def upload_photo(file: UploadFile = File(...), user: dict = Depends(require_role("mom", "dad"))):
    # Flutter re-encodes the avatar as a small PNG and strips camera metadata.
    data = await file.read(512 * 1024 + 1)
    if len(data) > 512 * 1024:
        raise HTTPException(413, "Please choose a smaller photo.")
    if (not data.startswith(bytes.fromhex("89504e470d0a1a0a0000000d49484452"))
            or not data.endswith(bytes.fromhex("0000000049454e44ae426082"))
            or any(not 0 < int.from_bytes(data[i:i+4], "big") <= 320 for i in (16, 20))):
        raise HTTPException(422, "Please choose another photo.")
    uid = user["uid"]
    path = StorageService.avatar_path(uid)
    StorageService.upload_attachment(path, data, "image/png")
    if not UserRepository.update_user(uid, {"has_profile_photo": True}):
        StorageService.delete_attachment(path)
        raise HTTPException(404, "Profile unavailable.")
    return {"success": True}


@router.get("/profile/photo")
async def get_photo(user: dict = Depends(require_role("mom", "dad"))):
    if not UserService.get_profile(user["uid"]).get("has_profile_photo"):
        raise HTTPException(404, "No profile photo.")
    try:
        data = StorageService.download_attachment(StorageService.avatar_path(user["uid"]))
    except StorageNotFoundError:
        raise HTTPException(404, "No profile photo.")
    return Response(data, media_type="image/png",
                    headers={"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"})


@router.delete("/profile/photo")
async def remove_photo(user: dict = Depends(require_role("mom", "dad"))):
    uid = user["uid"]
    StorageService.delete_attachment(StorageService.avatar_path(uid))
    UserRepository.update_user(uid, {"has_profile_photo": False, "profile_photo_url": None})
    return {"success": True}
