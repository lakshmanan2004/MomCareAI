from fastapi import HTTPException, status

from app.repositories.family_repository import FamilyRepository
from app.repositories.sharing_repository import SharingRepository
from app.repositories.user_repository import UserRepository
from app.schemas.sharing import SharingPermissionsUpdate


class SharingService:

    @staticmethod
    def verify_family_membership(family_id: str, uid: str):

        family = FamilyRepository.get_family(family_id)

        if not family:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Family not found."
            )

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
                detail="You are not a member of this family."
            )

        if family.get("status") != "active":
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Family is not active."
            )

        return family

    @staticmethod
    def get_permissions(family_id: str, current_user: dict):

        family = SharingService.verify_family_membership(
            family_id,
            current_user["uid"],
        )

        permissions = SharingRepository.get_permissions(
            family_id
        )

        if permissions is None:
            if family.get("mom_account_status", "active") != "active":
                return {
                    "pregnancy_profile": False,
                    "baby_development": False,
                    "appointments": False,
                    "mood_updates": False,
                    "kick_count": False,
                    "health_records": False,
                    "nutrition_updates": False,
                }
            permissions = SharingRepository.create_default_permissions(
                family_id
            )

        # Account-level privacy is an upper bound over family-level consent:
        # a Dad cannot read shared content when Mom has disabled family sharing.
        try:
            mom_profile = UserRepository.get_user(family.get("mom_uid", "")) or {}
        except RuntimeError as exc:
            if "Firebase is not initialized" not in str(exc):
                raise
            mom_profile = {}
        privacy = mom_profile.get("privacy_preferences") or {}
        if privacy.get("family_sharing") is False:
            permissions = {key: False for key in permissions}

        return permissions

    @staticmethod
    def update_permissions(
        family_id: str,
        current_user: dict,
        request: SharingPermissionsUpdate,
    ):

        family = SharingService.verify_family_membership(
            family_id,
            current_user["uid"],
        )

        if current_user.get("role") != "mom":
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only Mom can change sharing permissions."
            )

        if (
            family.get("mom_uid") != current_user["uid"]
            or family.get("mom_account_status", "active") != "active"
            or family.get("owner_uid", family.get("mom_uid")) != current_user["uid"]
        ):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only the active family owner can change permissions."
            )

        update_data = request.model_dump(
            exclude_unset=True,
            exclude_none=True,
        )

        if not update_data:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No permission changes provided."
            )

        existing = SharingRepository.get_permissions(family_id)

        if existing is None:
            SharingRepository.create_default_permissions(family_id)

        return SharingRepository.update_permissions(
            family_id,
            update_data,
        )
