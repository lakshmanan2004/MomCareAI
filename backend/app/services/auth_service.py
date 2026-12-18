from email.message import EmailMessage
import smtplib

from fastapi import HTTPException, status
from firebase_admin import auth
from firebase_admin.exceptions import FirebaseError
import httpx

from app.core.config import settings
from app.services.firebase import initialize_firebase


class AuthService:

    @staticmethod
    def _get_firebase_user(uid: str) -> auth.UserRecord:
        initialize_firebase()

        try:
            return auth.get_user(uid)
        except auth.UserNotFoundError:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Firebase user record not found.",
            )
        except FirebaseError:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Failed to communicate with Firebase Authentication.",
            )

    @staticmethod
    def _is_smtp_configured() -> bool:
        return bool(settings.SMTP_HOST and settings.SMTP_FROM_EMAIL)

    @staticmethod
    def _brevo_sender_email() -> str:
        return (
            settings.BREVO_SENDER_EMAIL
            or settings.SMTP_FROM_EMAIL
            or settings.SMTP_USER
        ).strip()

    @staticmethod
    def _is_brevo_configured() -> bool:
        return bool(settings.BREVO_API_KEY.strip() and AuthService._brevo_sender_email())

    @staticmethod
    def _send_brevo_email(recipient_email: str, verification_link: str) -> None:
        sender_email = AuthService._brevo_sender_email()
        sender_name = (settings.BREVO_SENDER_NAME or settings.APP_NAME).strip()
        payload = {
            "sender": {
                "name": sender_name,
                "email": sender_email,
            },
            "to": [{"email": recipient_email}],
            "subject": f"Verify your email for {settings.APP_NAME}",
            "textContent": (
                "Please verify your email address by opening the link below:\n\n"
                f"{verification_link}\n\n"
                "If you did not request this verification email, you can ignore it."
            ),
            "htmlContent": (
                f"<p>Please verify your email address for <strong>{settings.APP_NAME}</strong> "
                "by clicking the button below:</p>"
                f'<p><a href="{verification_link}">Verify Email Address</a></p>'
                "<p>If you did not request this verification email, you can safely ignore it.</p>"
            ),
        }
        response = httpx.post(
            "https://api.brevo.com/v3/smtp/email",
            headers={
                "api-key": settings.BREVO_API_KEY.strip(),
                "accept": "application/json",
                "content-type": "application/json",
            },
            json=payload,
            timeout=15.0,
        )
        response.raise_for_status()

    @staticmethod
    def _send_smtp_email(recipient_email: str, verification_link: str) -> None:
        message = EmailMessage()
        message["Subject"] = f"Verify your email for {settings.APP_NAME}"
        message["From"] = settings.SMTP_FROM_EMAIL
        message["To"] = recipient_email
        message.set_content(
            "Please verify your email address by opening the link below:\n\n"
            f"{verification_link}\n\n"
            "If you did not request this verification email, you can ignore it."
        )

        with smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=15) as server:
            if settings.SMTP_USE_TLS:
                server.starttls()
            if settings.SMTP_USER and settings.SMTP_PASSWORD:
                server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
            server.send_message(message)

    @staticmethod
    def get_verification_status(uid: str, token_email_verified: bool = False) -> dict:
        user_record = AuthService._get_firebase_user(uid)
        admin_verified = bool(user_record.email_verified)

        return {
            "uid": user_record.uid,
            "email": user_record.email,
            "email_verified": admin_verified,
            "disabled": bool(user_record.disabled),
            "needs_token_refresh": admin_verified and not token_email_verified,
        }

    @staticmethod
    def send_verification_email(uid: str) -> dict:
        user_record = AuthService._get_firebase_user(uid)

        if user_record.disabled:
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="User account is disabled.",
            )

        if not user_record.email:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="User account does not have an email address.",
            )

        if user_record.email_verified:
            return {
                "success": True,
                "message": "Email is already verified.",
                "email": user_record.email,
                "email_verified": True,
                "delivery_method": "already_verified",
                "verification_link": None,
            }

        action_code_settings = None
        if settings.FIREBASE_ACTION_CODE_URL:
            action_code_settings = auth.ActionCodeSettings(
                url=settings.FIREBASE_ACTION_CODE_URL,
            )

        try:
            verification_link = auth.generate_email_verification_link(
                user_record.email,
                action_code_settings=action_code_settings,
            )
        except auth.TooManyAttemptsTryLaterError:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many verification requests. Please try again later.",
            )
        except FirebaseError:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Failed to generate email verification link.",
            )

        if AuthService._is_brevo_configured():
            try:
                AuthService._send_brevo_email(user_record.email, verification_link)
            except Exception:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail="Failed to send verification email.",
                )

            return {
                "success": True,
                "message": "Verification email sent successfully.",
                "email": user_record.email,
                "email_verified": False,
                "delivery_method": "brevo",
                "verification_link": None,
            }

        if AuthService._is_smtp_configured():
            try:
                AuthService._send_smtp_email(user_record.email, verification_link)
            except Exception:
                raise HTTPException(
                    status_code=status.HTTP_502_BAD_GATEWAY,
                    detail="Failed to send verification email.",
                )

            return {
                "success": True,
                "message": "Verification email sent successfully.",
                "email": user_record.email,
                "email_verified": False,
                "delivery_method": "smtp",
                "verification_link": None,
            }

        if settings.APP_ENV.lower() == "development" and settings.DEBUG:
            return {
                "success": True,
                "message": (
                    "Email delivery is not configured. Open the development "
                    "verification link to verify your email, then refresh your "
                    "Firebase ID token."
                ),
                "email": user_record.email,
                "email_verified": False,
                "delivery_method": "dev_link",
                "verification_link": verification_link,
            }

        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Email delivery service is not configured.",
        )

    @staticmethod
    def refresh_verification_status(uid: str, token_email_verified: bool) -> dict:
        user_record = AuthService._get_firebase_user(uid)
        admin_verified = bool(user_record.email_verified)
        token_refreshed = admin_verified and token_email_verified

        if admin_verified and not token_email_verified:
            message = (
                "Email is verified in Firebase, but your ID token is stale. "
                "Refresh your Firebase ID token on the client and retry."
            )
        elif not admin_verified:
            message = "Email is not verified yet. Please open the verification link first."
        else:
            message = "Email verification confirmed and ID token is up to date."

        return {
            "success": admin_verified,
            "message": message,
            "uid": user_record.uid,
            "email": user_record.email,
            "email_verified": admin_verified,
            "token_email_verified": token_email_verified,
            "token_refreshed": token_refreshed,
        }

    @staticmethod
    def logout(uid: str) -> dict:
        initialize_firebase()

        try:
            auth.revoke_refresh_tokens(uid)
        except auth.UserNotFoundError:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Firebase user record not found.",
            )
        except FirebaseError:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Failed to revoke authentication session.",
            )
        except Exception:
            raise HTTPException(
                status_code=status.HTTP_502_BAD_GATEWAY,
                detail="Failed to revoke authentication session.",
            )

        # A logged-out device must not continue receiving family notifications.
        # Token cleanup is best-effort so an unavailable Firestore does not turn
        # a successful Firebase session revocation into a misleading failure.
        try:
            from app.repositories.device_token_repository import DeviceTokenRepository
            DeviceTokenRepository.revoke_all(uid)
        except Exception:
            pass

        return {
            "success": True,
            "message": "Logged out successfully.",
            "uid": uid,
        }
