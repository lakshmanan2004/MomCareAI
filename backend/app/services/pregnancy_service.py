
from datetime import date, datetime, timedelta, timezone

from fastapi import HTTPException, status

from app.repositories.pregnancy_repository import PregnancyRepository
from app.schemas.pregnancy import (
    PregnancyProfileCreate,
    PregnancyProfileUpdate,
)
from app.services.sharing_service import SharingService


class PregnancyService:

    @staticmethod
    def verify_family(family_id: str, uid: str):
        return SharingService.verify_family_membership(family_id, uid)

    @staticmethod
    def calculate_pregnancy_progress(last_menstrual_period=None, expected_due_date=None, today=None):
        today = today or datetime.now(timezone.utc).date()
        if last_menstrual_period and last_menstrual_period > today:
            raise HTTPException(400, "Last menstrual period cannot be in the future.")
        if not expected_due_date and not last_menstrual_period:
            raise HTTPException(400, "Please enter a date.")
        due = expected_due_date or PregnancyService.calculate_expected_due_date(last_menstrual_period)
        if (last_menstrual_period and due <= last_menstrual_period) or (due - today).days > 280:
            raise HTTPException(400, "Please check your estimated due date.")
        days = 280 + (today - due).days
        weeks, extra = divmod(days, 7)
        days_past_due = max(0, (today - due).days)
        # DEF-009: Preserve legitimate overdue tracking (e.g. 40–45w) without
        # mutating user dates or auto-transitioning to postpartum. Flag records
        # beyond 45 completed weeks (315 days) as needing date/delivery review.
        return {
            "gestational_days": days, "pregnancy_week": weeks, "day_in_week": extra,
            "remaining_days": max(0, 280 - days), "progress": min(1.0, days / 280),
            "trimester": 1 if weeks < 14 else 2 if weeks < 28 else 3,
            "days_past_due": days_past_due,
            "is_overdue": days_past_due > 0,
            "needs_date_review": days > 315,
        }

    @staticmethod
    def calculate_expected_due_date(last_menstrual_period: date) -> date:
        try:
            return last_menstrual_period + timedelta(days=280)
        except OverflowError:
            raise HTTPException(400, "Please check your period date.")

    @staticmethod
    def _dated(profile, offset):
        def parse(value):
            return date.fromisoformat(value) if isinstance(value, str) else value

        today = datetime.now(timezone(timedelta(minutes=offset))).date()
        today = parse(profile.get("actual_delivery_date")) or today
        progress = PregnancyService.calculate_pregnancy_progress(
            parse(profile.get("last_menstrual_period")), parse(profile.get("expected_due_date")), today
        )
        return {**profile, "pregnancy_progress": progress}

    @staticmethod
    def create_profile(
        family_id: str,
        current_user: dict,
        request: PregnancyProfileCreate,
        offset: int = 0,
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

        profile_data = request.model_dump()
        profile_data["due_date_override"] = request.expected_due_date is not None
        if not request.expected_due_date:
            profile_data["expected_due_date"] = PregnancyService.calculate_expected_due_date(
                request.last_menstrual_period
            )
        PregnancyService._dated(profile_data, offset)

        created_profile = PregnancyRepository.create_profile(
            family_id,
            profile_data,
        )

        if created_profile is None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Pregnancy profile already exists."
            )

        return PregnancyService._dated(created_profile, offset)


    @staticmethod
    def get_profile(family_id: str, current_user: dict, offset: int = 0):

        # Dad access requires active family membership AND Mom's explicit permission
        # before any pregnancy profile data is retrieved.
        if current_user.get("role") == "dad":
            permissions = SharingService.get_permissions(
                family_id,
                current_user,
            )

            if not permissions.get("pregnancy_profile", False):
                raise HTTPException(
                    status_code=status.HTTP_403_FORBIDDEN,
                    detail="Mom has not allowed pregnancy profile sharing."
                )
        else:
            SharingService.verify_family_membership(
                family_id,
                current_user["uid"],
            )

        profile = PregnancyRepository.get_profile(family_id)

        if not profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Pregnancy profile not found."
            )

        if current_user.get("role") == "dad":
            profile = {k: v for k, v in profile.items() if k != "setup_details"}
        return PregnancyService._dated(profile, offset)

    @staticmethod
    def update_profile(
        family_id: str,
        current_user: dict,
        request: PregnancyProfileUpdate,
        offset: int = 0,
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

        if request.expected_due_date:
            update_data["due_date_override"] = True
        elif request.last_menstrual_period:
            # Preserve clinician corrections. Legacy profiles lack a source flag.
            old_lmp = existing.get("last_menstrual_period")
            old_due = existing.get("expected_due_date")
            inferred = bool(old_due) and (not old_lmp or
                (date.fromisoformat(str(old_due)) - date.fromisoformat(str(old_lmp))).days != 280)
            if not existing.get("due_date_override", inferred):
                update_data["expected_due_date"] = PregnancyService.calculate_expected_due_date(
                    request.last_menstrual_period
                )
        PregnancyService._dated({**existing, **update_data}, offset)
        serialized = {k: v.isoformat() if isinstance(v, date) else v for k, v in update_data.items()}
        saved = PregnancyRepository.update_profile(family_id, serialized)
        if not saved:
            raise HTTPException(409, "This pregnancy is already complete.")
        return PregnancyService._dated(saved, offset)

    @staticmethod
    def confirm_delivery(uid, request, offset):
        today = datetime.now(timezone(timedelta(minutes=offset))).date()
        if request.actual_delivery_date > today:
            raise HTTPException(400, "Please select today or an earlier date.")
        if not PregnancyRepository.confirm_delivery(uid, request.actual_delivery_date):
            raise HTTPException(409, "Please check the delivery date and your existing records.")
        return {"actual_delivery_date": request.actual_delivery_date, "stage": "postpartum"}

    @staticmethod
    def clear_delivery(uid):
        if not PregnancyRepository.clear_delivery(uid):
            raise HTTPException(403, "Unable to reset delivery state for this account.")
        return {"success": True, "stage": "pregnancy"}
