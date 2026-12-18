from fastapi import APIRouter, Depends, status

from app.core.security import get_current_user
from app.repositories.device_token_repository import DeviceTokenRepository
from app.schemas.device_tokens import DeviceTokenRegistration, DeviceTokenResponse


router = APIRouter(prefix="/notifications/device-tokens", tags=["Notifications"])


@router.post("", response_model=DeviceTokenResponse, status_code=status.HTTP_200_OK)
def register_device_token(
    request: DeviceTokenRegistration,
    current_user: dict = Depends(get_current_user),
):
    DeviceTokenRepository.register(current_user["uid"], request.token, request.platform)
    return {"success": True, "token_registered": True}


@router.post("/revoke", response_model=DeviceTokenResponse)
def revoke_device_token(
    request: DeviceTokenRegistration,
    current_user: dict = Depends(get_current_user),
):
    DeviceTokenRepository.revoke(current_user["uid"], request.token)
    return {"success": True, "token_registered": False}


@router.delete("/all", response_model=DeviceTokenResponse)
def revoke_all_device_tokens(current_user: dict = Depends(get_current_user)):
    DeviceTokenRepository.revoke_all(current_user["uid"])
    return {"success": True, "token_registered": False}
