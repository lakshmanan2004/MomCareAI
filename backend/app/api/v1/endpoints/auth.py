
from fastapi import APIRouter, Depends

from app.core.security import get_authenticated_token, get_current_user
from app.schemas.auth import (
    LogoutResponse,
    SendVerificationEmailResponse,
    VerificationRefreshResponse,
    VerificationStatusResponse,
)
from app.services.auth_service import AuthService


router = APIRouter(
    prefix="/auth",
    tags=["Authentication"],
)


@router.get("/me")
async def get_my_profile(
    current_user: dict = Depends(get_current_user),
):
    return {
        "success": True,
        "message": "Authentication successful",
        "user": current_user,
    }


@router.get(
    "/verification-status",
    response_model=VerificationStatusResponse,
)
async def get_verification_status(
    current_user: dict = Depends(get_current_user),
):
    return AuthService.get_verification_status(
        uid=current_user["uid"],
        token_email_verified=current_user.get("email_verified", False),
    )


@router.post(
    "/send-verification-email",
    response_model=SendVerificationEmailResponse,
)
async def send_verification_email(
    current_user: dict = Depends(get_current_user),
):
    return AuthService.send_verification_email(
        uid=current_user["uid"],
    )


@router.post(
    "/verification-refresh",
    response_model=VerificationRefreshResponse,
)
async def refresh_verification_status(
    current_user: dict = Depends(get_current_user),
):
    return AuthService.refresh_verification_status(
        uid=current_user["uid"],
        token_email_verified=current_user.get("email_verified", False),
    )


@router.post(
    "/logout",
    response_model=LogoutResponse,
)
async def logout(
    current_user: dict = Depends(get_authenticated_token),
):
    return AuthService.logout(uid=current_user["uid"])
