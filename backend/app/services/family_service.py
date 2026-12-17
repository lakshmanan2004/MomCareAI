from fastapi import HTTPException, status

from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.schemas.family import FamilyCreate


class FamilyService:

    @staticmethod
    def create_family(mom_uid: str, request: FamilyCreate):

        mom_profile = UserRepository.get_user(mom_uid)

        if not mom_profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Mom profile not found."
            )

        if mom_profile.get("role") != "mom":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only Mom accounts can create a family."
            )

        existing_family = FamilyRepository.get_family_by_mom_uid(
            mom_uid
        )

        if existing_family:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="You already have a family profile."
            )

        partner_email = request.partner_email.lower().strip()

        if partner_email == (mom_profile.get("email") or "").lower():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Partner email cannot be your own email."
            )

        family = FamilyRepository.create_family(
            mom_uid=mom_uid,
            partner_email=partner_email,
        )

        return {
            "success": True,
            "message": "Family invitation created successfully.",
            "family": family,
            "invitation": {
                "invitation_id": family["invitation_id"],
                "partner_email": partner_email,
                "status": "pending",
            },
        }

    @staticmethod
    def accept_invitation(dad_uid: str, dad_email: str):

        dad_profile = UserRepository.get_user(dad_uid)

        if not dad_profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Dad profile not found."
            )

        if dad_profile.get("role") != "dad":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only Dad accounts can accept invitations."
            )

        if dad_profile.get("family_id"):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="You are already linked to a family."
            )

        invitation = FamilyRepository.get_pending_invitation_by_email(
            dad_email
        )

        if not invitation:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="No pending family invitation found."
            )

        result = FamilyRepository.accept_invitation(
            invitation_id=invitation["invitation_id"],
            dad_uid=dad_uid,
        )

        if not result:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This invitation is no longer available."
            )

        return {
            "success": True,
            "message": "Family invitation accepted successfully.",
            "family": result,
        }

    @staticmethod
    def reject_invitation(dad_uid: str, dad_email: str):
        dad_profile = UserRepository.get_user(dad_uid)
        if not dad_profile:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dad profile not found.")
        if dad_profile.get("role") != "dad":
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only Dad accounts can reject invitations.")
        if not dad_email:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="A valid email address is required.")
        rejected = FamilyRepository.reject_pending_invitation(dad_email, dad_uid)
        if not rejected:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No pending invitation found.")
        return {"success": True, "invitation": rejected}

    @staticmethod
    def get_family(family_id: str):

        family = FamilyRepository.get_family(family_id)

        if not family:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Family not found."
            )

        return family
