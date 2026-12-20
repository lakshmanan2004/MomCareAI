import pytest
from fastapi import HTTPException

from app.api.v1.endpoints.care import Change, next_revision, validate_change


def test_private_care_validation():
    change = Change(uid="a", revision=0, data={"memories": [], "tasks": []})
    assert validate_change("memories", change, "a") == {
        **change.data,
        "appointmentFrequency": "none",
        "appointmentStartDate": None,
    }
    for uid, status in [("b", 403), ("a", 422)]:
        change.data["localPath"] = "private"
        with pytest.raises(HTTPException) as error:
            validate_change("memories", change, uid)
        assert error.value.status_code == status


def test_delivery_and_revision_fences():
    change = Change(uid="a", revision=0, data={})
    def save(owner, previous):
        return next_revision(owner, "postpartum", previous, change, {})
    owner = {"role": "mom"}
    with pytest.raises(HTTPException):
        save(owner, {})
    owner["actual_delivery_date"] = "2026-01-01"
    assert save(owner, {}) == 1
    assert save(owner, {"revision": 1, "data": {}}) == 1
    with pytest.raises(HTTPException):
        save(owner, {"revision": 1, "data": {"babyName": "new"}})
    with pytest.raises(HTTPException):
        save(dict(owner, deletion_status="pending"), {})


def test_memory_media_bounds():
    from app.services.memory_media import decode_photo, photo_ids
    from app.services.storage_service import StorageService

    with pytest.raises(HTTPException):
        decode_photo("ZXhhbXBsZQ==")
    with pytest.raises(HTTPException):
        photo_ids({"memories": [{"photos": [{"id": "a"}, {"id": "a"}]}]})
    for invalid in ["memories/../file.png", "memories/user/photo_1.png"]:
        with pytest.raises(ValueError):
            StorageService.validate_storage_path(invalid)
