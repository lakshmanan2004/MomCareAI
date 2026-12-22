import html
import logging

import httpx
from fastapi import HTTPException, status

from app.core.config import settings
from app.repositories.family_repository import FamilyRepository
from app.repositories.user_repository import UserRepository
from app.schemas.family import FamilyCreate

logger = logging.getLogger(__name__)


class FamilyService:

    @staticmethod
    def _send_invitation_email(recipient_email: str, inviter_name: str) -> bool:
        api_key = (settings.BREVO_API_KEY or "").strip()
        sender_email = (settings.BREVO_SENDER_EMAIL or settings.SMTP_FROM_EMAIL or "").strip()
        if not api_key or not sender_email:
            return False

        sender_name = (settings.BREVO_SENDER_NAME or settings.APP_NAME).strip()
        safe_name = (inviter_name or "Mom").strip()[:80]
        escaped_name = html.escape(safe_name)
        app_name = html.escape(settings.APP_NAME)
        payload = {
            "sender": {"name": sender_name, "email": sender_email},
            "to": [{"email": recipient_email}],
            "subject": f"{safe_name} invited you to join {settings.APP_NAME}",
            "textContent": (
                f"{safe_name} has invited you to connect on {settings.APP_NAME}.\n\n"
                "To accept:\n"
                f"1. Open {settings.APP_NAME} and sign in with this verified email address ({recipient_email}).\n"
                "2. Select the Dad Portal and open Family Sharing.\n"
                "3. Tap Accept on the invitation.\n\n"
                "This invitation stays valid for 7 days."
            ),
            "htmlContent": (
                f"<p><strong>{escaped_name}</strong> has invited you to connect on "
                f"<strong>{app_name}</strong>.</p>"
                "<p>To accept your invitation:</p>"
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

        family = FamilyRepository.create_family(
            mom_uid=mom_uid,
            partner_email=partner_email,
            existing_id=existing_family["family_id"] if existing_family else None,
        )

        if not family:
            raise HTTPException(409, "A family link or invitation already exists.")
        if not partner_email:
            return {"success": True, "family": family}
        inviter_name = (mom_profile.get("display_name") or "Mom").strip()
        email_sent = FamilyService._send_invitation_email(
            recipient_email=partner_email,
            inviter_name=inviter_name,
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
        mom_profile = UserRepository.get_user(mom_uid) or {}
        inviter_name = (mom_profile.get("display_name") or "Mom").strip()
        email_sent = FamilyService._send_invitation_email(
            recipient_email=invite["partner_email"],
            inviter_name=inviter_name,
        )
        return {
            "success": True,
            "email_sent": email_sent,
            "partner_email": invite["partner_email"],
        }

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
