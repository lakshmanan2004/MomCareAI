
import logging

from firebase_admin import auth
from fastapi import Depends, HTTPException, status
from fastapi.security import (
    HTTPBearer,
    HTTPAuthorizationCredentials,
)

from app.services.firebase import initialize_firebase
from app.repositories.user_repository import UserRepository


bearer_scheme = HTTPBearer(auto_error=False)
BLOCKED_DELETION_STATUSES = {
    "pending",
    "processing",
    "auth_deleted",
    "cleanup_pending",
    "completed",
}
logger = logging.getLogger(__name__)


def _verify_firebase_token(
    credentials: HTTPAuthorizationCredentials | None,
) -> dict:
    if credentials is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication credentials are required.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    initialize_firebase()

    try:
        return auth.verify_id_token(
            credentials.credentials,
            check_revoked=True,
            clock_skew_seconds=10,
        )
    except Exception as exc:
        # Keep the bearer token out of logs, but record Firebase's reason so
        # expired, revoked, and wrong-project tokens can be distinguished.
        logger.warning("Firebase ID token verification failed: %s", exc)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired authentication token.",
            headers={"WWW-Authenticate": "Bearer"},
        )


async def get_authenticated_token(
    credentials: HTTPAuthorizationCredentials | None = Depends(
        bearer_scheme
    ),
):
    decoded_token = _verify_firebase_token(credentials)
    uid = decoded_token["uid"]
    user_profile = UserRepository.get_user(uid)

    if user_profile:
        account_status = user_profile.get("deletion_status", "active")
        if account_status in BLOCKED_DELETION_STATUSES:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This account is pending deletion.",
            )
    else:
        try:
            deletion = UserRepository.get_deletion_request(uid)
        except RuntimeError as exc:
            if "Firebase is not initialized" not in str(exc):
                raise
            deletion = None
        if isinstance(deletion, dict) and deletion.get("status") in BLOCKED_DELETION_STATUSES:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="This account is pending deletion.",
            )

    return {
        "uid": uid,
        "email": decoded_token.get("email"),
        "email_verified": decoded_token.get("email_verified", False),
    }


async def get_deletion_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
):
    """Identity-only dependency for resuming an account deletion request."""
    decoded_token = _verify_firebase_token(credentials)
    return {
        "uid": decoded_token["uid"],
        "email": decoded_token.get("email"),
        "auth_time": decoded_token.get("auth_time"),
    }


async def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(
        bearer_scheme
    ),
):
    decoded_token = _verify_firebase_token(credentials)
    uid = decoded_token["uid"]

    user_profile = UserRepository.get_user(uid)

    if not user_profile:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User account not found.",
        )

    account_status = user_profile.get(
        "deletion_status", "active"
    )

    if account_status in BLOCKED_DELETION_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="This account is pending deletion.",
        )

    return {
        "uid": uid,
        "email": decoded_token.get("email"),
        "email_verified": decoded_token.get(
            "email_verified", False
        ),
        "auth_time": decoded_token.get("auth_time"),
    }

def require_role(*allowed_roles: str):

    async def role_checker(
        current_user: dict = Depends(get_current_user),
    ):
        user_profile = UserRepository.get_user(
            current_user["uid"]
        )

        if not user_profile:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User profile not found.",
            )

        user_role = user_profile.get("role")

        if user_role not in allowed_roles:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="You do not have permission to access this resource.",
            )

        return {
            **current_user,
            "role": user_role,
            "family_id": user_profile.get("family_id"),
        }

    return role_checker
