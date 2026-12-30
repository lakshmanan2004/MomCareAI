import json
import logging

from fastapi import Response, APIRouter, Depends, HTTPException

logger = logging.getLogger(__name__)
from google.cloud import firestore
from pydantic import BaseModel, ConfigDict, Field, ValidationError

from app.core.security import require_role
from app.repositories.family_repository import FamilyRepository
from app.repositories.sharing_repository import SharingRepository
from app.schemas.care import BabyNames, Delivery, Memories, Postpartum, Wellness
from app.services import memory_media
from app.services.storage_service import StorageService
from app.services.firebase import get_firestore_client

router = APIRouter(prefix="/care", tags=["Private care"])
MODELS = dict(
    baby_names=BabyNames,
    delivery=Delivery,
    memories=Memories,
    postpartum=Postpartum,
    wellness=Wellness,
)


class Change(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)
    uid: str
    revision: int = Field(ge=0)
    data: dict
    photos: dict[str, str] = Field(default_factory=dict, max_length=5)


def validate_change(module, change, uid):
    if uid != change.uid:
        raise HTTPException(403, "Please check your account.")
    if module not in MODELS:
        raise HTTPException(404, "Unknown section.")
    try:
        data = MODELS[module].model_validate(change.data).model_dump(mode="json")
    except ValidationError:
        raise HTTPException(422, "Please check your entries.") from None
    if len(json.dumps(data, ensure_ascii=False).encode()) > 600000:
        raise HTTPException(413, "This section is full.")
    for rows in data.values():
        if isinstance(rows, list) and len({entry["id"] for entry in rows}) != len(rows):
            raise HTTPException(422, "Duplicate entries.")
    return data


def next_revision(owner, module, previous, change, data):
    if owner.get("role") != "mom" or owner.get("deletion_status", "active") != "active":
        raise HTTPException(403, "Account unavailable.")
    if module == "postpartum" and not owner.get("actual_delivery_date"):
        raise HTTPException(409, "Please confirm delivery first.")
    current = previous.get("revision", 0)
    if previous.get("data") == data:
        return current
    if change.revision != current:
        raise HTTPException(409, "Changes were made on another device.")
    return current + 1


@router.get("/shared")
def read_shared_wellness(
    response: Response,
    user: dict = Depends(require_role("dad")),
):
    """Read-only endpoint exposing only the wellness categories Mom enabled."""
    response.headers["Cache-Control"] = "no-store"
    family_id = user.get("family_id")
    if not family_id:
        return {
            "success": True,
            "has_family": False,
            "permissions": {
                "mood_updates": False,
                "kick_count": False,
                "nutrition_updates": False,
            },
            "mood_entries": None,
            "kick_sessions": None,
            "nutrition": None,
        }

    family = FamilyRepository.get_family(family_id)
    if (
        not isinstance(family, dict)
        or family.get("dad_uid") != user["uid"]
        or family.get("dad_account_status", "active") != "active"
        or family.get("mom_account_status", "active") != "active"
        or not family.get("mom_uid")
    ):
        raise HTTPException(403, "You are not an active member of this family.")

    perms = SharingRepository.get_permissions(family_id) or {}
    allow_mood = bool(perms.get("mood_updates"))
    allow_kick = bool(perms.get("kick_count"))
    allow_nutrition = bool(perms.get("nutrition_updates"))

    if not (allow_mood or allow_kick or allow_nutrition):
        return {
            "success": True,
            "has_family": True,
            "permissions": {
                "mood_updates": False,
                "kick_count": False,
                "nutrition_updates": False,
            },
            "mood_entries": None,
            "kick_sessions": None,
            "nutrition": None,
        }

    snap = (
        get_firestore_client()
        .collection("users")
        .document(family["mom_uid"])
        .collection("care")
        .document("wellness")
        .get()
    )
    wellness = (snap.to_dict() or {}).get("data") or {}

    mood_entries = None
    if allow_mood:
        raw_moods = [
            item for item in (wellness.get("moodEntries") or [])
            if isinstance(item, dict)
        ]
        raw_moods.sort(key=lambda x: str(x.get("recordedAt") or ""), reverse=True)
        mood_entries = raw_moods[:10]

    kick_sessions = None
    if allow_kick:
        raw_kicks = [
            item for item in (wellness.get("kickSessions") or [])
            if isinstance(item, dict)
        ]
        raw_kicks.sort(key=lambda x: str(x.get("endedAt") or ""), reverse=True)
        kick_sessions = [
            {
                "id": item.get("id", ""),
                "startedAt": item.get("startedAt"),
                "endedAt": item.get("endedAt"),
                "kickCount": len(item.get("kickTimestamps") or []),
            }
            for item in raw_kicks[:10]
        ]

    nutrition = None
    if allow_nutrition:
        raw_meals = [
            item for item in (wellness.get("mealEntries") or [])
            if isinstance(item, dict)
        ]
        raw_meals.sort(key=lambda x: str(x.get("mealTime") or ""), reverse=True)
        raw_water = [
            item for item in (wellness.get("waterEntries") or [])
            if isinstance(item, dict)
        ]
        raw_water.sort(key=lambda x: str(x.get("recordedAt") or ""), reverse=True)
        nutrition = {
            "meal_entries": raw_meals[:10],
            "water_entries": raw_water[:10],
            "water_target": wellness.get("waterTarget", 8),
        }

    return {
        "success": True,
        "has_family": True,
        "permissions": {
            "mood_updates": allow_mood,
            "kick_count": allow_kick,
            "nutrition_updates": allow_nutrition,
        },
        "mood_entries": mood_entries,
        "kick_sessions": kick_sessions,
        "nutrition": nutrition,
    }


@router.get("")
def read_all(user: dict = Depends(require_role("mom"))):
    ref = get_firestore_client().collection("users").document(user["uid"])
    return {"uid": user["uid"], "sections": {
        item.id: {"data": item.get("data"), "revision": item.get("revision")} for item in ref.collection("care").stream()
        if item.id in MODELS
    }}


@router.patch("/{module}")
def update(module: str, change: Change, user: dict = Depends(require_role("mom"))):
    data = validate_change(module, change, user["uid"])
    db = get_firestore_client()
    parent = db.collection("users").document(user["uid"])
    ref = parent.collection("care").document(module)

    staged = {}
    if change.photos:
        if module != "memories" or not change.photos.keys() <= memory_media.photo_ids(data):
            raise HTTPException(422, "Check your photos.")
        current = ref.get().to_dict() or {}
        if current.get("revision", 0) == change.revision:
            if change.photos.keys() & current.get("files", {}).keys():
                raise HTTPException(422, "Please choose a new photo.")
            staged = memory_media.stage(parent, change.photos)

    @firestore.transactional
    def save(tx):
        owner = parent.get(transaction=tx).to_dict() or {}
        previous = ref.get(transaction=tx).to_dict() or {}
        revision = next_revision(owner, module, previous, change, data)
        if revision == previous.get("revision"):
            return revision, list(staged.values())
        document = {"revision": revision, "data": data}
        removed = []
        if module == "memories":
            ids = memory_media.photo_ids(data)
            files = {**previous.get("files", {}), **staged}
            if not ids <= files.keys():
                raise HTTPException(422, "Please select the missing photos again.")
            document["files"] = {k: files[k] for k in ids}
            removed = [files[k] for k in files.keys() - ids]
            for key in staged.values():
                tx.update(parent.collection("memory_files").document(key), {"state": "active"})
            for key in removed:
                tx.update(parent.collection("memory_files").document(key), {"state": "retired"})
        tx.set(ref, document)
        return revision, removed

    try:
        revision, removed = save(db.transaction())
    except HTTPException:
        for key in staged.values():
            memory_media.remove(parent, key)
        raise
    for key in removed:
        try:
            memory_media.remove(parent, key)
        except Exception as exc:
            # DEF-017: Do not fail an already-committed Firestore update if
            # storage cleanup hits a transient error; key stays tracked as retired.
            logger.warning("Retired memory photo cleanup deferred: %s", type(exc).__name__)
    return {"revision": revision}


@router.get("/memories/photos/{photo_id}")
def photo(photo_id: str, user: dict = Depends(require_role("mom"))):
    parent = get_firestore_client().collection("users").document(user["uid"])
    current = parent.collection("care").document("memories").get().to_dict() or {}
    key = current.get("files", {}).get(photo_id)
    if key is None:
        raise HTTPException(404, "Photo unavailable.")
    content = StorageService.download_attachment(memory_media.path(parent.id, key))
    return Response(content, media_type="image/png",
                    headers={"Cache-Control": "no-store", "X-Content-Type-Options": "nosniff"})
