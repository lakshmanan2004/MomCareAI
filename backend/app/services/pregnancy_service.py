
from datetime import date

from fastapi import HTTPException, status

from app.repositories.family_repository import FamilyRepository
from app.repositories.pregnancy_repository import PregnancyRepository
from app.repositories.sharing_repository import SharingRepository
from app.schemas.pregnancy import (
    PregnancyProfileCreate,
    PregnancyProfileUpdate,
)


class PregnancyService:

    @staticmethod
    def verify_family(family_id: str, uid: str):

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
    def calculate_pregnancy_progress(last_menstrual_period: date):

        if not isinstance(last_menstrual_period, date):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid last menstrual period date."
            )

        today = date.today()

        if last_menstrual_period > today:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Last menstrual period cannot be in the future."
            )

        gestational_days = (today - last_menstrual_period).days

        pregnancy_weeks, remaining_days = divmod(
            gestational_days, 7
        )

        return {
            "gestational_days": gestational_days,
            "pregnancy_week": pregnancy_weeks,
            "remaining_days": remaining_days,
        }
      
    @staticmethod
    def calculate_expected_due_date(last_menstrual_period: date) -> date:

        from datetime import timedelta

        return last_menstrual_period + timedelta(days=280)

    
    @staticmethod
    def create_profile(
        family_id: str,
        current_user: dict,
        request: PregnancyProfileCreate,
    ):

        family = PregnancyService.verify_family(
            family_id,
            current_user["uid"],
        )

        if (
            current_user.get("role") != "mom"
            or family.get("mom_uid") != current_user["uid"]
            or family.get("mom_account_status", "active") != "active"
            or family.get("owner_uid", family.get("mom_uid")) != current_user["uid"]
        ):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only Mom can create pregnancy profile."
            )

        if PregnancyRepository.get_profile(family_id):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Pregnancy profile already exists."
            )

        if request.last_menstrual_period > date.today():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Last menstrual period cannot be in the future."
            )

        profile_data = request.model_dump()

        if profile_data.get("expected_due_date") is None:
            profile_data["expected_due_date"] = (
                PregnancyService.calculate_expected_due_date(
                    request.last_menstrual_period
                )
            )

        created_profile = PregnancyRepository.create_profile(
            family_id,
            profile_data,
        )

        if created_profile is None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Pregnancy profile already exists."
            )

        return created_profile


    @staticmethod
    def get_profile(family_id: str, current_user: dict):

        PregnancyService.verify_family(
            family_id,
            current_user["uid"],
        )

        profile = PregnancyRepository.get_profile(family_id)

        if not profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Pregnancy profile not found."
            )

        # Dad access requires Mom's explicit permission
        if current_user.get("role") == "dad":

            permissions = SharingRepository.get_permissions(
                family_id
            ) or {}

            if not permissions.get("pregnancy_profile", False):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Mom has not allowed pregnancy profile sharing."
                )

        last_menstrual_period = date.fromisoformat(
            profile["last_menstrual_period"]
        )

        progress = PregnancyService.calculate_pregnancy_progress(
            last_menstrual_period
        )

        return {
            **profile,
            "pregnancy_progress": progress,
        }



    @staticmethod
    def update_profile(
        family_id: str,
        current_user: dict,
        request: PregnancyProfileUpdate,
    ):

        family = PregnancyService.verify_family(
            family_id,
            current_user["uid"],
        )

        if (
            current_user.get("role") != "mom"
            or family.get("mom_uid") != current_user["uid"]
            or family.get("mom_account_status", "active") != "active"
            or family.get("owner_uid", family.get("mom_uid")) != current_user["uid"]
        ):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Only Mom can update pregnancy profile."
            )

        existing = PregnancyRepository.get_profile(family_id)

        if not existing:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Pregnancy profile not found."
            )

        update_data = request.model_dump(
            exclude_unset=True,
            exclude_none=True,
        )

        if not update_data:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="No changes provided."
            )

        updated_lmp = update_data.get(
            "last_menstrual_period",
            existing["last_menstrual_period"],
        )

        updated_due_date = update_data.get(
            "expected_due_date",
            existing.get("expected_due_date"),
        )

        if isinstance(updated_lmp, str):
            updated_lmp = date.fromisoformat(updated_lmp)

        if isinstance(updated_due_date, str):
            updated_due_date = date.fromisoformat(updated_due_date)

        if updated_lmp > date.today():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Last menstrual period cannot be in the future."
            )

        if updated_due_date and updated_due_date < updated_lmp:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Expected due date cannot be before the last menstrual period."
            )

        return PregnancyRepository.update_profile(
            family_id,
            update_data,
        )
