import hashlib
import hmac
import html
import logging
import secrets

import httpx
from fastapi import HTTPException, status
from firebase_admin import auth as firebase_auth

from app.core.config import settings
from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.schemas.family import FamilyCreate
from app.services.firebase import initialize_firebase

logger = logging.getLogger(__name__)


class FamilyService:
    MAX_INVITE_CODE_ATTEMPTS = 5
    _HMAC_PREFIX = "hmac-v1:"
    _GENERIC_CLAIM_ERROR = (
        "Unable to claim invitation. Please check your email and 6-digit invite code."
    )

    @staticmethod
    def _invite_hmac_secret() -> bytes:
        secret = (settings.INVITE_CODE_SECRET or "").strip()
        if secret:
            return secret.encode("utf-8")
        if settings.APP_ENV.strip().lower() == "production":
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Invitation service is temporarily unavailable.",
            )
        # Development/test fallback only; production requires INVITE_CODE_SECRET >= 32 chars.
        return b"momcare-dev-only-invite-hmac-key"

    @staticmethod
    def _generate_invite_code() -> tuple[str, str]:
        code = f"{secrets.randbelow(900000) + 100000:06d}"
        digest = FamilyService._hash_invite_code(code)
        return code, digest

    @staticmethod
    def _hash_invite_code(code: str) -> str:
        mac = hmac.new(
            FamilyService._invite_hmac_secret(),
            code.strip().encode("utf-8"),
            hashlib.sha256,
        ).hexdigest()
        return f"{FamilyService._HMAC_PREFIX}{mac}"

    @staticmethod
    def _verify_invite_code(code: str, stored_hash: str) -> bool:
        cleaned_code = code.strip()
        cleaned_hash = (stored_hash or "").strip()
        if not cleaned_code or not cleaned_hash:
            return False
        if cleaned_hash.startswith(FamilyService._HMAC_PREFIX):
            expected = FamilyService._hash_invite_code(cleaned_code)
            return hmac.compare_digest(cleaned_hash, expected)
        # Bounded backward compatibility for legacy unsalted SHA-256 pending invites (expire <= 7 days).
        legacy = hashlib.sha256(cleaned_code.encode("utf-8")).hexdigest()
        return hmac.compare_digest(cleaned_hash, legacy)

    @staticmethod
    def _send_invitation_email(
        recipient_email: str,
        inviter_name: str,
        invite_code: str | None = None,
    ) -> bool:
        api_key = (settings.BREVO_API_KEY or "").strip()
        sender_email = (settings.BREVO_SENDER_EMAIL or settings.SMTP_FROM_EMAIL or "").strip()
        if not api_key or not sender_email:
            return False

        sender_name = (settings.BREVO_SENDER_NAME or settings.APP_NAME).strip()
        safe_name = (inviter_name or "Mom").strip()[:80]
        escaped_name = html.escape(safe_name)
        app_name = html.escape(settings.APP_NAME)
        code_text = (
            f"\nYour 6-digit invite code: {invite_code}\n\n"
            "Quick Join (1 step):\n"
            f"1. Open {settings.APP_NAME} → Dad Portal → \"Join with Invite Code\".\n"
            f"2. Enter this email ({recipient_email}), the 6-digit code above, and set a password.\n"
            if invite_code
            else ""
        )
        code_html = (
            "<div style='margin:16px 0;padding:14px 18px;border-radius:12px;"
            "background:#eef6ff;border:1px solid #bfdbfe;text-align:center;'>"
            "<div style='font-size:12px;color:#3b5b7e;margin-bottom:4px;'>"
            "Your 6-digit invite code</div>"
            f"<div style='font-size:28px;font-weight:700;letter-spacing:6px;color:#1d4ed8;'>"
            f"{html.escape(invite_code)}</div></div>"
            "<p><strong>Quick Join (1 step):</strong> Open the <strong>Dad Portal</strong> "
            "&rarr; tap <strong>Join with Invite Code</strong> &rarr; enter this email, "
            "the 6-digit code, and set your password.</p>"
            if invite_code
            else ""
        )
        payload = {
            "sender": {"name": sender_name, "email": sender_email},
            "to": [{"email": recipient_email}],
            "subject": f"{safe_name} invited you to join {settings.APP_NAME}",
            "textContent": (
                f"{safe_name} has invited you to connect on {settings.APP_NAME}.\n"
                f"{code_text}\n"
                "Or accept manually:\n"
                f"1. Open {settings.APP_NAME} and sign in with this verified email address ({recipient_email}).\n"
                "2. Select the Dad Portal and open Family Sharing.\n"
                "3. Tap Accept on the invitation.\n\n"
                "This invitation stays valid for 7 days."
            ),
            "htmlContent": (
                f"<p><strong>{escaped_name}</strong> has invited you to connect on "
                f"<strong>{app_name}</strong>.</p>"
                f"{code_html}"
                "<p>Or accept manually:</p>"
                "<ol>"
                f"<li>Open <strong>{app_name}</strong> and sign in with this verified email address "
                f"(<code>{html.escape(recipient_email)}</code>).</li>"
                "<li>Open the <strong>Dad Portal</strong> &rarr; <strong>Family Sharing</strong>.</li>"
                "<li>Tap <strong>Accept</strong>.</li>"
                "</ol>"
                "<p>This invitation stays valid for 7 days.</p>"
            ),
        }
        try:
            response = httpx.post(
                "https://api.brevo.com/v3/smtp/email",
                headers={
                    "api-key": api_key,
                    "accept": "application/json",
                    "content-type": "application/json",
                },
                json=payload,
                timeout=15.0,
            )
            response.raise_for_status()
            return True
        except Exception as exc:
            logger.warning("Family invitation email failed to send: %s", exc)
            return False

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

        partner_email = (request.partner_email or "").lower().strip()
        if partner_email and partner_email == (mom_profile.get("email") or "").lower():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Partner email cannot be your own email."
            )

        invite_code, invite_code_hash = (
            FamilyService._generate_invite_code() if partner_email else (None, None)
        )
        family_kwargs = {
            "mom_uid": mom_uid,
            "partner_email": partner_email,
            "existing_id": existing_family["family_id"] if existing_family else None,
        }
        if invite_code_hash is not None:
            family_kwargs["invite_code_hash"] = invite_code_hash
        family = FamilyRepository.create_family(**family_kwargs)

        if not family:
            raise HTTPException(409, "A family link or invitation already exists.")
        if not partner_email:
            return {"success": True, "family": family}
        inviter_name = (mom_profile.get("display_name") or "Mom").strip()
        email_sent = FamilyService._send_invitation_email(
            recipient_email=partner_email,
            inviter_name=inviter_name,
            invite_code=invite_code,
        )
        return {
            "success": True,
            "message": "Family invitation created successfully.",
            "family": family,
            "invitation": {
                "invitation_id": family["invitation_id"],
                "partner_email": partner_email,
                "status": "pending",
                "email_sent": email_sent,
            },
        }

    @staticmethod
    def current_invitation(uid, email=None):
        if email:
            invite = FamilyRepository.get_pending_invitation_by_email(email)
            if invite:
                sender = UserRepository.get_user(invite["created_by_uid"]) or {}
                return {"invitation_id": invite["invitation_id"], "sender": sender.get("display_name")}
        else:
            invite = FamilyRepository.get_pending_invitation_by_mom(uid)
            if invite:
                return {"partner_email": invite["partner_email"]}
        return {}

    @staticmethod
    def accept_invitation(dad_uid: str, dad_email: str, invitation_id=None):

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

        if not invitation or (invitation_id and invitation_id != invitation["invitation_id"]):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="No pending family invitation found."
            )

        result = FamilyRepository.accept_invitation(
            invitation_id=invitation["invitation_id"],
            dad_uid=dad_uid,
            email=dad_email,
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
    def reject_invitation(dad_uid: str, dad_email: str, invitation_id=None):
        dad_profile = UserRepository.get_user(dad_uid)
        if not dad_profile:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Dad profile not found.")
        if dad_profile.get("role") != "dad":
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Only Dad accounts can reject invitations.")
        if not dad_email:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="A valid email address is required.")
        if invitation_id:
            rejected = FamilyRepository.reject_pending_invitation(dad_email, dad_uid, invitation_id)
        else:
            rejected = FamilyRepository.reject_pending_invitation(dad_email, dad_uid)
        if not rejected:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No pending invitation found.")
        return {"success": True, "invitation": rejected}

    @staticmethod
    def cancel_invitation(mom_uid: str):
        cancelled = FamilyRepository.cancel_pending_invitation(mom_uid)
        if not cancelled:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="No pending invitation found.",
            )
        return {"success": True, "invitation": cancelled}

    @staticmethod
    def resend_invitation(mom_uid: str):
        invite = FamilyRepository.get_pending_invitation_by_mom(mom_uid)
        if not invite or not invite.get("partner_email"):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="No pending invitation found.",
            )
        invite_code, invite_code_hash = FamilyService._generate_invite_code()
        FamilyRepository.update_invitation_code_hash(
            invite["invitation_id"],
            invite_code_hash,
        )
        mom_profile = UserRepository.get_user(mom_uid) or {}
        inviter_name = (mom_profile.get("display_name") or "Mom").strip()
        email_sent = FamilyService._send_invitation_email(
            recipient_email=invite["partner_email"],
            inviter_name=inviter_name,
            invite_code=invite_code,
        )
        return {
            "success": True,
            "email_sent": email_sent,
            "partner_email": invite["partner_email"],
        }

    @staticmethod
    def claim_invitation_with_code(
        *,
        email: str,
        invite_code: str,
        password: str,
        display_name: str = "Dad",
    ):
        normalized_email = email.lower().strip()
        clean_code = invite_code.strip()
        if not normalized_email or len(clean_code) != 6 or not clean_code.isdigit():
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Enter a valid email and 6-digit invite code.",
            )
        if len(password) < 8:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Password must be at least 8 characters.",
            )

        invite = FamilyRepository.get_pending_invitation_by_email(normalized_email)
        if not invite:
            # Uniform error prevents email/invitation enumeration (DEF-005).
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=FamilyService._GENERIC_CLAIM_ERROR,
            )

        stored_hash = invite.get("invite_code_hash")
        if not stored_hash:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=FamilyService._GENERIC_CLAIM_ERROR,
            )

        attempts = int(invite.get("code_attempts") or 0)
        if attempts >= FamilyService.MAX_INVITE_CODE_ATTEMPTS:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many wrong attempts. Ask Mom to resend a new invite code.",
            )

        if not FamilyService._verify_invite_code(clean_code, stored_hash):
            FamilyRepository.increment_code_attempts(invite["invitation_id"])
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=FamilyService._GENERIC_CLAIM_ERROR,
            )

        app = initialize_firebase()
        try:
            fb_user = firebase_auth.create_user(
                email=normalized_email,
                password=password,
                display_name=(display_name.strip() or "Dad")[:80],
                email_verified=True,
                app=app,
            )
        except firebase_auth.EmailAlreadyExistsError:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="An account already exists for this email. Please sign in and accept your invitation.",
            ) from None
        except Exception as exc:
            logger.exception("Failed to create Dad user via invite code: %s", exc)
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Could not create account right now. Please try again.",
            ) from None

        dad_uid = fb_user.uid
        clean_name = (display_name.strip() or "Dad")[:80]
        try:
            UserRepository.create_user(
                dad_uid,
                {
                    "email": normalized_email,
                    "role": "dad",
                    "display_name": clean_name,
                    "email_verified": True,
                    "deletion_status": "active",
                },
            )
        except Exception:
            # Safe to roll back: accept_invitation has not been attempted yet.
            FamilyService._rollback_unlinked_dad_account(app, dad_uid)
            raise

        # Ambiguous exceptions during accept_invitation are NOT rolled back so
        # we never delete an account whose invitation acceptance may have committed.
        family = FamilyRepository.accept_invitation(
            invitation_id=invite["invitation_id"],
            dad_uid=dad_uid,
            email=normalized_email,
        )
        if not family:
            # DEF-013: Safe to clean up because accept_invitation definitively returned None.
            FamilyService._rollback_unlinked_dad_account(app, dad_uid)
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This invitation is no longer available.",
            )

        return {
            "success": True,
            "message": "Account created and linked to Mom successfully.",
            "uid": dad_uid,
            "email": normalized_email,
            "family": family,
        }

    @staticmethod
    def _rollback_unlinked_dad_account(app, dad_uid: str) -> None:
        """Best-effort cleanup for DEF-013 when invite acceptance fails post-creation."""
        try:
            firebase_auth.delete_user(dad_uid, app=app)
        except Exception as exc:
            logger.warning("Failed to rollback Firebase Auth user (%s).", type(exc).__name__)
        if hasattr(UserRepository, "delete_user"):
            try:
                UserRepository.delete_user(dad_uid)
            except Exception as exc:
                logger.warning("Failed to rollback user profile (%s).", type(exc).__name__)

    @staticmethod
    def unlink(family_id: str, uid: str):
        if not FamilyRepository.unlink(family_id, uid):
            raise HTTPException(403, "This family link is unavailable.")
        return {"success": True}

    @staticmethod
    def get_family(family_id: str):

        family = FamilyRepository.get_family(family_id)

        if not family:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Family not found."
            )

        return family
