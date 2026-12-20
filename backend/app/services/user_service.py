
from datetime import date

from fastapi import HTTPException, status
from firebase_admin import auth

from app.core.config import settings
from app.repositories.family_repository import FamilyRepository
from app.repositories.ai_repository import AIRepository
from app.repositories.health_record_repository import HealthRecordRepository
from app.repositories.user_repository import UserRepository
from app.repositories.vitals_repository import VitalsRepository
from app.schemas.user import UserProfileCreate, UserProfileUpdate
from app.services.storage_service import StorageService


class UserService:

    @staticmethod
    def _serialize_profile_fields(data: dict) -> dict:
        # Pydantic keeps date fields as ``datetime.date`` objects, while
        # Firestore accepts datetime values but not plain date values.
        # Serialize every profile date consistently before writing.
        return {
            key: value.isoformat() if isinstance(value, date) else value
            for key, value in data.items()
        }

    @staticmethod
    def create_profile(uid: str, email: str | None, profile: UserProfileCreate):
        existing_user = UserRepository.get_user(uid)

        if existing_user:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="User profile already exists."
            )

        profile_data = UserService._serialize_profile_fields(
            profile.model_dump(exclude_none=True)
        )
        profile_data["email"] = email
        profile_data["deletion_status"] = "active"

        return UserRepository.create_user(
            uid=uid,
            profile_data=profile_data
        )

    @staticmethod
    def get_profile(uid: str):
        user = UserRepository.get_user(uid)

        if not user:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User profile not found."
            )

        return user
      

    @staticmethod
    def update_profile(uid: str, profile: UserProfileUpdate):
        existing_user = UserRepository.get_user(uid)

        if not existing_user:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User profile not found."
            )

        update_data = UserService._serialize_profile_fields(
            profile.model_dump(exclude_unset=True)
        )

        # Defense-in-depth: never allow identity, role, email, or ownership mutation
        for protected_field in (
            "uid",
            "role",
            "email",
            "family_id",
            "created_at",
            "deletion_status",
        ):
            update_data.pop(protected_field, None)

        if not update_data:
            return existing_user

        return UserRepository.update_user(
            uid=uid,
            update_data=update_data,
        )

    
    @staticmethod
    def _is_dad_eligible_for_ownership(dad_uid: str) -> bool:
        dad_profile = UserRepository.get_user(dad_uid)
        if not dad_profile:
            return False
        if dad_profile.get("deletion_status", "active") != "active":
            return False

        try:
            dad_auth = auth.get_user(dad_uid)
            if getattr(dad_auth, "disabled", False):
                return False
            if not getattr(dad_auth, "email_verified", False):
                return False
        except Exception:
            return False

        return True

    @staticmethod
    def _evaluate_family_policy(uid: str, user_profile: dict | None) -> dict | None:
        if not isinstance(user_profile, dict):
            return None

        role = user_profile.get("role")
        if role not in ("mom", "dad"):
            return None

        family_id = user_profile.get("family_id")
        family = None
        if family_id:
            family = FamilyRepository.get_family(family_id)
        elif role == "mom":
            family = FamilyRepository.get_family_by_mom_uid(uid)
        elif role == "dad":
            family = FamilyRepository.get_family_by_dad_uid(uid)

        if not family:
            return {"role": role, "action": "none", "family_id": family_id}

        resolved_family_id = family.get("family_id", family_id)
        if role == "mom":
            dad_uid = family.get("dad_uid")
            dad_active = family.get("dad_account_status") == "active"
            if dad_uid and dad_active and UserService._is_dad_eligible_for_ownership(dad_uid):
                return {
                    "role": "mom",
                    "action": "transfer_to_dad",
                    "family_id": resolved_family_id,
                    "dad_uid": dad_uid,
                }
            return {
                "role": "mom",
                "action": "archive_without_transfer",
                "family_id": resolved_family_id,
            }

        return {
            "role": "dad",
            "action": "deactivate_dad",
            "family_id": resolved_family_id,
        }

    @staticmethod
    def _apply_family_policy(uid: str, policy: dict | None) -> None:
        if not policy or policy.get("action") == "none":
            return

        family_id = policy.get("family_id")
        if not family_id:
            return

        action = policy.get("action")
        if action == "transfer_to_dad":
            FamilyRepository.transfer_ownership_to_dad(
                family_id=family_id,
                mom_uid=uid,
                dad_uid=policy["dad_uid"],
                reason="mom_account_deleted",
            )
        elif action == "archive_without_transfer":
            FamilyRepository.mark_mom_deleted_without_transfer(
                family_id=family_id,
                mom_uid=uid,
                retention_days=settings.SHARED_DATA_RETENTION_DAYS,
            )
        elif action == "deactivate_dad":
            FamilyRepository.deactivate_dad_membership(
                family_id=family_id,
                dad_uid=uid,
                retention_days=settings.SHARED_DATA_RETENTION_DAYS,
            )

    @staticmethod
    def get_deletion_status(uid: str):
        deletion_request = UserRepository.get_deletion_request(uid)
        if not deletion_request:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="No account deletion request found.",
            )
        return deletion_request

    @staticmethod
    def _cleanup_user_health_data(uid: str) -> None:
        try:
            records_page = HealthRecordRepository.list_records(
                owner_uid=uid,
                limit=HealthRecordRepository.MAX_LIMIT,
                include_deleted=True,
            )
        except RuntimeError as exc:
            if "Firebase is not initialized" in str(exc):
                return
            raise

        while True:
            records = records_page.get("records", [])
            for record in records:
                record_id = record["record_id"]
                attachment = record.get("attachment")
                storage_path = (
                    attachment.get("storage_path")
                    if isinstance(attachment, dict)
                    else None
                )
                expected_prefix = f"health_records/{uid}/{record_id}/"
                if storage_path and storage_path.startswith(expected_prefix):
                    StorageService.delete_attachment(storage_path)
                HealthRecordRepository.hard_delete_record(
                    record_id=record_id,
                    owner_uid=uid,
                )

            if not records_page.get("has_more"):
                break
            records_page = HealthRecordRepository.list_records(
                owner_uid=uid,
                limit=HealthRecordRepository.MAX_LIMIT,
                cursor=records_page.get("next_cursor"),
                include_deleted=True,
            )

        vitals_page = VitalsRepository.list_vitals(
            owner_uid=uid,
            limit=VitalsRepository.MAX_LIMIT,
            include_deleted=True,
        )
        while True:
            for vital in vitals_page.get("vitals", []):
                VitalsRepository.hard_delete_vital(
                    vital_id=vital["vital_id"],
                    owner_uid=uid,
                )
            if not vitals_page.get("has_more"):
                break
            vitals_page = VitalsRepository.list_vitals(
                owner_uid=uid,
                limit=VitalsRepository.MAX_LIMIT,
                cursor=vitals_page.get("next_cursor"),
                include_deleted=True,
            )

    @staticmethod
    def _cleanup_user_conversations(uid: str) -> None:
        try:
            AIRepository.delete_conversations_for_user(uid)
        except RuntimeError as exc:
            if "Firebase is not initialized" in str(exc):
                return
            raise

    @staticmethod
    def delete_account(uid: str):
        existing_request = UserRepository.get_deletion_request(uid)
        if isinstance(existing_request, dict):
            if existing_request.get("status") == "completed":
                return {
                    "success": True,
                    "status": "completed",
                    "message": "Account deletion already completed.",
                }

        already_auth_deleted = (
            isinstance(existing_request, dict)
            and bool(existing_request.get("auth_deleted", False))
        )

        existing_user = UserRepository.get_user(uid)

        deletion_started = isinstance(existing_request, dict) and existing_request.get("status") in {
            "pending", "failed", "cleanup_pending", "auth_deleted"
        }
        if not existing_user and not already_auth_deleted and not deletion_started:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User profile not found."
            )

        # Evaluate family lifecycle policy before deleting authentication
        family_policy = UserService._evaluate_family_policy(uid, existing_user)

        # Create a persistent deletion request (idempotent)
        UserRepository.create_deletion_request(uid)

        # Mark account as pending deletion if profile still exists
        if existing_user:
            UserRepository.update_user(
                uid,
                {"deletion_status": "pending"}
            )

        # Remove account-owned and policy-governed data before deleting Firebase
        # Auth, so a failed cleanup can be retried after password reauthentication.
        try:
            UserService._apply_family_policy(uid, family_policy)
            UserService._cleanup_user_health_data(uid)
            UserService._cleanup_user_conversations(uid)
            if existing_user:
                if existing_user.get("has_profile_photo"):
                    StorageService.delete_attachment(StorageService.avatar_path(uid))
                UserRepository.delete_user(uid)
        except Exception:
            remaining_profile = UserRepository.get_user(uid)
            if remaining_profile:
                UserRepository.update_user(uid, {"deletion_status": "cleanup_pending"})
            UserRepository.update_deletion_request(
                uid,
                {"status": "cleanup_pending", "error": "Account data cleanup failed; retry is available."},
            )
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Account data cleanup failed. Sign in again and retry deletion.",
            )

        # Delete Firebase Authentication only after Firestore/storage cleanup.
        if not already_auth_deleted:
            try:
                auth.delete_user(uid)
            except auth.UserNotFoundError:
                pass
            except Exception:
                if UserRepository.get_user(uid):
                    UserRepository.update_user(uid, {"deletion_status": "cleanup_pending"})
                UserRepository.update_deletion_request(
                    uid,
                    {"status": "cleanup_pending", "error": "Firebase Authentication deletion failed."},
                )
                raise HTTPException(
                    status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                    detail="Authentication deletion failed. Sign in again and retry.",
                )
            UserRepository.update_deletion_request(
                uid,
                {"auth_deleted": True, "status": "cleanup_pending", "error": None},
            )

        # Mark deletion as completed
        UserRepository.update_deletion_request(
            uid,
            {
                "status": "completed",
                "cleanup_completed": True,
                "error": None
            }
        )

        return {
            "success": True,
            "status": "completed",
            "message": "User account deleted successfully."
        }
