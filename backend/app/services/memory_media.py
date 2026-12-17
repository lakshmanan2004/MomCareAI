import base64
import uuid

from fastapi import HTTPException

from app.services.storage_service import StorageService


def photo_ids(data):
    ids = [photo["id"] for item in data.get("memories", []) for photo in item["photos"]]
    if len(set(ids)) != len(ids) or len(ids) > 40:
        raise HTTPException(422, "Please keep up to 40 different photos.")
    return set(ids)


def decode_photo(encoded):
    try:
        if len(encoded) > 1500000:
            raise ValueError
        data = base64.b64decode(encoded, validate=True)
        if (data.startswith(bytes.fromhex("89504e470d0a1a0a0000000d49484452"))
                and data.endswith(bytes.fromhex("0000000049454e44ae426082"))
                and all(0 < int.from_bytes(data[i:i+4], "big") <= 512 for i in (16, 20))):
            return data
    except ValueError:
        pass
    raise HTTPException(422, "Please choose a different photo.")


def path(uid, key):
    return f"memories/{uid}/{key}.png"


def remove(parent, key):
    StorageService.delete_attachment(path(parent.id, key))
    parent.collection("memory_files").document(key).delete()


def stage(parent, photos):
    if len(photos) > 5:
        raise HTTPException(413, "Add up to five photos at a time.")
    files = {}
    try:
        for photo_id, encoded in photos.items():
            data = decode_photo(encoded)
            key = uuid.uuid4().hex
            # Register before upload so interrupted requests remain discoverable
            # during account deletion, even if the storage response was lost.
            parent.collection("memory_files").document(key).create({"state": "pending"})
            files[photo_id] = key
            StorageService.upload_attachment(path(parent.id, key), data, "image/png")
    except Exception:
        for key in files.values():
            remove(parent, key)
        raise
    return files
