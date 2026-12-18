from datetime import datetime, timezone
from hashlib import sha256

from fastapi import HTTPException, status

from app.services.firebase import get_firestore_client


class DeviceTokenRepository:
    COLLECTION = "device_tokens"

    @staticmethod
    def _id(token: str) -> str:
        return sha256(token.encode("utf-8")).hexdigest()

    @classmethod
    def register(cls, uid: str, token: str, platform: str) -> None:
        now = datetime.now(timezone.utc)
        ref = get_firestore_client().collection(cls.COLLECTION).document(cls._id(token))
        existing = ref.get().to_dict() or {}
        if existing.get("uid") not in (None, uid):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This device token belongs to another account.",
            )
        ref.set({
            "uid": uid,
            "token": token,
            "platform": platform,
            "updated_at": now,
            "created_at": (ref.get().to_dict() or {}).get("created_at", now),
        })

    @classmethod
    def revoke(cls, uid: str, token: str) -> bool:
        ref = get_firestore_client().collection(cls.COLLECTION).document(cls._id(token))
        snapshot = ref.get()
        if not snapshot.exists or snapshot.to_dict().get("uid") != uid:
            return False
        ref.delete()
        return True

    @classmethod
    def revoke_all(cls, uid: str) -> int:
        db = get_firestore_client()
        snapshots = db.collection(cls.COLLECTION).where("uid", "==", uid).stream()
        count = 0
        for snapshot in snapshots:
            snapshot.reference.delete()
            count += 1
        return count

    @classmethod
    def list_for_user(cls, uid: str) -> list[dict]:
        """Return only active tokens owned by the authenticated account."""
        db = get_firestore_client()
        return [
            snapshot.to_dict() or {}
            for snapshot in db.collection(cls.COLLECTION)
            .where("uid", "==", uid)
            .stream()
        ]
