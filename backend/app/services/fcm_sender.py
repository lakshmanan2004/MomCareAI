from __future__ import annotations

import logging

from firebase_admin import messaging

from app.repositories.device_token_repository import DeviceTokenRepository
from app.repositories.user_repository import UserRepository
from app.services.firebase import initialize_firebase


logger = logging.getLogger(__name__)
_PREFERENCE_KEYS = {"family", "appointments", "tasks", "reminders"}


def send_to_user(
    uid: str,
    *,
    category: str,
    title: str,
    body: str,
    data: dict[str, str] | None = None,
    dry_run: bool = False,
) -> dict[str, int]:
    """Send privacy-safe FCM content only to tokens owned by ``uid``.

    This deliberately accepts already-sanitized text and does not include
    pregnancy, health, or family details in the lock-screen payload.
    """
    if category not in _PREFERENCE_KEYS:
        raise ValueError("Unsupported notification category.")
    if len(title) > 80 or len(body) > 160:
        raise ValueError("Notification content exceeds privacy-safe limits.")

    profile = UserRepository.get_user(uid) or {}
    preferences = profile.get("notification_preferences") or {}
    if preferences.get(category, True) is False:
        return {"sent": 0, "skipped": 0, "disabled": 1}

    app = initialize_firebase()
    sent = 0
    skipped = 0
    for record in DeviceTokenRepository.list_for_user(uid):
        token = record.get("token")
        if not token or record.get("uid") != uid:
            skipped += 1
            continue
        payload = {str(k): str(v) for k, v in (data or {}).items()}
        payload["category"] = category
        message = messaging.Message(
            token=token,
            notification=messaging.Notification(title=title, body=body),
            data=payload,
        )
        try:
            messaging.send(message, app=app, dry_run=dry_run)
            sent += 1
        except messaging.UnregisteredError:
            DeviceTokenRepository.revoke(uid, token)
            skipped += 1
        except Exception as exc:
            logger.warning("FCM send failed for category=%s: %s", category, type(exc).__name__)
            skipped += 1
    return {"sent": sent, "skipped": skipped, "disabled": 0}
