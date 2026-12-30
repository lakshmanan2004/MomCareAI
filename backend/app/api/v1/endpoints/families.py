
from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel, ConfigDict, Field

from app.core.config import settings
from app.core.rate_limiter import RateLimiter, resolve_client_ip
from app.core.security import require_role
from app.repositories.user_repository import UserRepository
from app.schemas.family import FamilyCreate
from app.services.auth_service import AuthService
from app.services.family_service import FamilyService


router = APIRouter(
    prefix="/families",
    tags=["Family Management"],
)


@router.post("/")
async def create_family(
    request: FamilyCreate,
    current_user: dict = Depends(require_role("mom")),
):
    return FamilyService.create_family(
        mom_uid=current_user["uid"],
        request=request,
    )


@router.get("/{family_id}")
async def get_family(
    family_id: str,
    current_user: dict = Depends(
        require_role("mom", "dad")
    ),
):
    family = FamilyService.get_family(family_id)
    uid = current_user["uid"]
    is_active_mom = (
        uid == family.get("mom_uid")
        and family.get("mom_account_status", "active") == "active"
    )
    dad_default_status = "active" if family.get("dad_uid") else "not_linked"
    is_active_dad = (
        uid == family.get("dad_uid")
        and family.get("dad_account_status", dad_default_status) == "active"
    )

    if not (is_active_mom or is_active_dad):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You are not a member of this family.",
        )

    partner_uid = (
        family.get("dad_uid")
        if is_active_mom
        else (family.get("mom_uid") if is_active_dad else None)
    )
    if partner_uid:
        partner_profile = UserRepository.get_user(partner_uid)
        if isinstance(partner_profile, dict):
            return {
                **family,
                "partner_summary": {
                    "display_name": partner_profile.get("display_name") or "",
                    "email": partner_profile.get("email") or "",
                    "phone_number": partner_profile.get("phone_number")
                    or partner_profile.get("contact_phone")
                    or "",
                },
            }

    return family


@router.get("/invitations/current")
async def current_invitation(current_user: dict = Depends(require_role("mom", "dad"))):
    if current_user["role"] == "mom":
        return FamilyService.current_invitation(current_user["uid"])
    verification = AuthService.get_verification_status(
        uid=current_user["uid"], token_email_verified=current_user.get("email_verified", False)
    )
    email = verification.get("email") or current_user.get("email")
    if not verification["email_verified"] or not email:
        raise HTTPException(403, "Please verify your email first.")
    return FamilyService.current_invitation(current_user["uid"], email)


@router.post("/invitations/accept")
async def accept_family_invitation(
    invitation_id: str | None = None,
    current_user: dict = Depends(require_role("dad")),
):
    verification = AuthService.get_verification_status(
        uid=current_user["uid"],
        token_email_verified=current_user.get("email_verified", False),
    )

    if not verification["email_verified"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Please verify your email before accepting an invitation.",
        )

    dad_email = verification.get("email") or current_user.get("email")
    if not dad_email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="A valid email address is required.",
        )

    return FamilyService.accept_invitation(
        dad_uid=current_user["uid"],
        dad_email=dad_email, invitation_id=invitation_id,
    )


@router.post("/invitations/reject")
async def reject_family_invitation(
    invitation_id: str | None = None,
    current_user: dict = Depends(require_role("dad")),
):
    verification = AuthService.get_verification_status(
        uid=current_user["uid"],
        token_email_verified=current_user.get("email_verified", False),
    )
    if not verification["email_verified"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Please verify your email before rejecting an invitation.",
        )
    dad_email = verification.get("email") or current_user.get("email")
    return FamilyService.reject_invitation(
        dad_uid=current_user["uid"], dad_email=dad_email, invitation_id=invitation_id
    )


class InviteCodeClaimRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: str = Field(min_length=5, max_length=254)
    invite_code: str = Field(min_length=6, max_length=6)
    password: str = Field(min_length=8, max_length=128)
    display_name: str = Field(default="Dad", max_length=80)


_invite_rate_limiter = RateLimiter()


@router.post("/invitations/claim")
async def claim_family_invitation(
    request: InviteCodeClaimRequest,
    http_request: Request,
):
    client_ip = resolve_client_ip(http_request)
    _invite_rate_limiter.enforce(
        bucket="invite_claim_ip",
        subject=client_ip,
        max_requests=settings.INVITE_CLAIM_RATE_LIMIT_MAX_REQUESTS,
        window_seconds=settings.INVITE_CLAIM_RATE_LIMIT_WINDOW_SECONDS,
    )
    _invite_rate_limiter.enforce(
        bucket="invite_claim_email",
        subject=request.email,
        max_requests=settings.INVITE_CLAIM_RATE_LIMIT_MAX_REQUESTS,
        window_seconds=settings.INVITE_CLAIM_RATE_LIMIT_WINDOW_SECONDS,
    )
    return FamilyService.claim_invitation_with_code(
        email=request.email,
        invite_code=request.invite_code,
        password=request.password,
        display_name=request.display_name,
    )


@router.delete("/invitations/current")
async def cancel_family_invitation(
    current_user: dict = Depends(require_role("mom")),
):
    return FamilyService.cancel_invitation(mom_uid=current_user["uid"])


@router.post("/invitations/resend")
async def resend_family_invitation(
    current_user: dict = Depends(require_role("mom")),
):
    return FamilyService.resend_invitation(mom_uid=current_user["uid"])


@router.post("/{family_id}/unlink")
async def unlink_family(
    family_id: str,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    return FamilyService.unlink(family_id, current_user["uid"])
