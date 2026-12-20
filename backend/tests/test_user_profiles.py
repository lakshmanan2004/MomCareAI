from datetime import date, timedelta
from fastapi.testclient import TestClient
import pytest

from app.main import app
from app.repositories.user_repository import UserRepository


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr("app.main.initialize_firebase", lambda: None)
    monkeypatch.setattr("app.core.security.initialize_firebase", lambda: None)
    return TestClient(app)


def _mock_token(monkeypatch, uid: str, email: str):
    monkeypatch.setattr(
        "app.core.security.auth.verify_id_token",
        lambda token, **_kwargs: {
            "uid": uid,
            "email": email,
            "email_verified": True,
        },
    )


def _in_memory_user_repo(monkeypatch, initial_store: dict | None = None):
    store = dict(initial_store or {})

    def get_user(uid: str):
        doc = store.get(uid)
        return dict(doc) if doc is not None else None

    def create_user(uid: str, profile_data: dict):
        doc = {
            **profile_data,
            "uid": uid,
            "created_at": "2026-12-16T00:00:00Z",
            "updated_at": "2026-12-16T00:00:00Z",
        }
        store[uid] = doc
        return dict(doc)

    def update_user(uid: str, update_data: dict):
        if uid not in store:
            return None
        store[uid] = {
            **store[uid],
            **update_data,
            "updated_at": "2026-12-16T01:00:00Z",
        }
        return dict(store[uid])

    monkeypatch.setattr(UserRepository, "get_user", get_user)
    monkeypatch.setattr(UserRepository, "create_user", create_user)
    monkeypatch.setattr(UserRepository, "update_user", update_user)
    return store


def test_mom_profile_creation_with_full_fields(client, monkeypatch):
    _mock_token(monkeypatch, uid="mom-1", email="mom1@example.com")
    store = _in_memory_user_repo(monkeypatch)

    response = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Kavitha",
            "role": "mom",
            "date_of_birth": "1996-05-14",
            "phone_number": "+91 9876543210",
            "profile_photo_url": "https://example.com/photos/mom1.jpg",
            "preferred_language": "ta",
            "timezone": "Asia/Kolkata",
            "address_line": "12 Anna Salai",
            "city": "Chennai",
            "state": "Tamil Nadu",
            "postal_code": "600002",
            "country": "India",
            "contact_name": "Arun",
            "relationship": "Husband",
            "contact_phone": "+91 9876500000",
        },
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["uid"] == "mom-1"
    assert body["email"] == "mom1@example.com"
    assert body["role"] == "mom"
    assert body["preferred_language"] == "ta"
    assert body["city"] == "Chennai"
    assert body["contact_name"] == "Arun"
    assert store["mom-1"]["date_of_birth"] == "1996-05-14"


def test_dad_profile_creation(client, monkeypatch):
    _mock_token(monkeypatch, uid="dad-1", email="dad1@example.com")
    _in_memory_user_repo(monkeypatch)

    response = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Arun",
            "role": "dad",
            "phone_number": "9876500000",
            "preferred_language": "en",
            "city": "Madurai",
        },
        headers={"Authorization": "Bearer dad-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["uid"] == "dad-1"
    assert body["role"] == "dad"
    assert body["preferred_language"] == "en"
    assert body["city"] == "Madurai"


def test_profile_retrieval(client, monkeypatch):
    _mock_token(monkeypatch, uid="mom-1", email="mom1@example.com")
    _in_memory_user_repo(
        monkeypatch,
        initial_store={
            "mom-1": {
                "uid": "mom-1",
                "email": "mom1@example.com",
                "display_name": "Kavitha",
                "role": "mom",
                "preferred_language": "ta",
                "city": "Chennai",
                "created_at": "2026-12-15T00:00:00Z",
                "updated_at": "2026-12-15T00:00:00Z",
            }
        },
    )

    response = client.get(
        "/api/v1/users/profile",
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["uid"] == "mom-1"
    assert body["preferred_language"] == "ta"
    assert body["city"] == "Chennai"


def test_partial_profile_update_preserves_existing_fields(client, monkeypatch):
    _mock_token(monkeypatch, uid="mom-1", email="mom1@example.com")
    store = _in_memory_user_repo(
        monkeypatch,
        initial_store={
            "mom-1": {
                "uid": "mom-1",
                "email": "mom1@example.com",
                "display_name": "Kavitha",
                "role": "mom",
                "family_id": "fam-1",
                "preferred_language": "en",
                "city": "Chennai",
                "custom_legacy_flag": True,
                "created_at": "2026-12-15T00:00:00Z",
                "updated_at": "2026-12-15T00:00:00Z",
            }
        },
    )

    response = client.patch(
        "/api/v1/users/profile",
        json={
            "preferred_language": "ta",
            "phone_number": "   ",  # Empty whitespace normalizes to None
            "contact_name": "Arun",
        },
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["display_name"] == "Kavitha"
    assert body["city"] == "Chennai"
    assert body["family_id"] == "fam-1"
    assert body["preferred_language"] == "ta"
    assert body["phone_number"] is None
    assert body["contact_name"] == "Arun"
    assert store["mom-1"]["custom_legacy_flag"] is True


def test_invalid_language_rejected(client, monkeypatch):
    _mock_token(monkeypatch, uid="mom-1", email="mom1@example.com")
    _in_memory_user_repo(monkeypatch)

    response = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Kavitha",
            "role": "mom",
            "preferred_language": "fr",
        },
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 422


def test_invalid_date_of_birth_and_phone_rejected(client, monkeypatch):
    _mock_token(monkeypatch, uid="mom-1", email="mom1@example.com")
    _in_memory_user_repo(monkeypatch)

    future_dob = (date.today() + timedelta(days=5)).isoformat()
    res_future_dob = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Kavitha",
            "role": "mom",
            "date_of_birth": future_dob,
        },
        headers={"Authorization": "Bearer mom-token"},
    )
    assert res_future_dob.status_code == 422

    res_bad_phone = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Kavitha",
            "role": "mom",
            "phone_number": "123",
        },
        headers={"Authorization": "Bearer mom-token"},
    )
    assert res_bad_phone.status_code == 422

    res_bad_contact_phone = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Kavitha",
            "role": "mom",
            "contact_phone": "not-a-phone",
        },
        headers={"Authorization": "Bearer mom-token"},
    )
    assert res_bad_contact_phone.status_code == 422

    res_data_uri = client.post(
        "/api/v1/users/profile",
        json={
            "display_name": "Kavitha",
            "role": "mom",
            "profile_photo_url": "data:image/png;base64,AAAA",
        },
        headers={"Authorization": "Bearer mom-token"},
    )
    assert res_data_uri.status_code == 422


@pytest.mark.parametrize(
    "forbidden_payload",
    [
        {"role": "dad"},
        {"uid": "other-uid"},
        {"email": "hacked@example.com"},
        {"family_id": "fam-999"},
        {"arbitrary_field": "unexpected"},
    ],
)
def test_cannot_modify_protected_or_arbitrary_fields(client, monkeypatch, forbidden_payload):
    _mock_token(monkeypatch, uid="mom-1", email="mom1@example.com")
    _in_memory_user_repo(
        monkeypatch,
        initial_store={
            "mom-1": {
                "uid": "mom-1",
                "email": "mom1@example.com",
                "display_name": "Kavitha",
                "role": "mom",
                "created_at": "2026-12-15T00:00:00Z",
                "updated_at": "2026-12-15T00:00:00Z",
            }
        },
    )

    response = client.patch(
        "/api/v1/users/profile",
        json=forbidden_payload,
        headers={"Authorization": "Bearer mom-token"},
    )

    assert response.status_code == 422


def test_backward_compatibility_with_legacy_firestore_document(client, monkeypatch):
    _mock_token(monkeypatch, uid="legacy-mom", email="legacy@example.com")
    _in_memory_user_repo(
        monkeypatch,
        initial_store={
            "legacy-mom": {
                "uid": "legacy-mom",
                "email": "legacy@example.com",
                "display_name": "Legacy Mom",
                "role": "mom",
                "created_at": "2026-11-01T00:00:00Z",
                "updated_at": "2026-11-01T00:00:00Z",
            }
        },
    )

    response = client.get(
        "/api/v1/users/profile",
        headers={"Authorization": "Bearer legacy-token"},
    )

    assert response.status_code == 200
    body = response.json()
    assert body["uid"] == "legacy-mom"
    assert body["deletion_status"] == "active"
    assert body["preferred_language"] is None
    assert body["city"] is None


def test_cross_user_access_is_rejected_and_isolated(client, monkeypatch):
    _mock_token(monkeypatch, uid="user-a", email="a@example.com")
    store = _in_memory_user_repo(
        monkeypatch,
        initial_store={
            "user-a": {
                "uid": "user-a",
                "email": "a@example.com",
                "display_name": "User A",
                "role": "mom",
                "created_at": "2026-12-15T00:00:00Z",
                "updated_at": "2026-12-15T00:00:00Z",
            },
            "user-b": {
                "uid": "user-b",
                "email": "b@example.com",
                "display_name": "User B",
                "role": "dad",
                "created_at": "2026-12-15T00:00:00Z",
                "updated_at": "2026-12-15T00:00:00Z",
            },
        },
    )

    # Attempting to target user-b via body uid is rejected
    res_patch = client.patch(
        "/api/v1/users/profile",
        json={"uid": "user-b", "display_name": "Tampered"},
        headers={"Authorization": "Bearer user-a-token"},
    )
    assert res_patch.status_code == 422
    assert store["user-b"]["display_name"] == "User B"

    # GET only returns user-a's own profile
    res_get = client.get(
        "/api/v1/users/profile",
        headers={"Authorization": "Bearer user-a-token"},
    )
    assert res_get.status_code == 200
    assert res_get.json()["uid"] == "user-a"


def test_unknown_dates_complete_setup_without_pregnancy_data(client, monkeypatch):
    _mock_token(monkeypatch, "m", "mom@example.com")
    store = _in_memory_user_repo(monkeypatch)
    headers = {"Authorization": "Bearer synthetic"}
    url = "/api/v1/users/profile"
    assert client.post(url, json={"display_name": "Test Mom", "role": "mom"}, headers=headers).status_code == 200
    assert client.patch(url, json={"pregnancy_setup_completed": True}, headers=headers).status_code == 200
    assert client.get(url, headers=headers).json()["pregnancy_setup_completed"]
    assert "last_menstrual_period" not in store["m"] and "expected_due_date" not in store["m"]


def test_delivery_requires_a_real_confirmation_and_mom(client, monkeypatch):
    from app.repositories.pregnancy_repository import PregnancyRepository
    _mock_token(monkeypatch, "m", "mom@example.com")
    store = _in_memory_user_repo(monkeypatch)
    headers = {"Authorization": "Bearer synthetic"}
    client.post("/api/v1/users/profile", json={"display_name": "Test Mom", "role": "mom"}, headers=headers)
    updated = []
    monkeypatch.setattr(PregnancyRepository, "confirm_delivery",
                        lambda uid, day: updated.append((uid, day)) or True)
    def confirm(day, flag=True):
        return client.post("/api/v1/users/delivery", headers=headers,
                           json={"actual_delivery_date": str(day), "confirmed": flag})
    past = date.today() - timedelta(days=2)
    assert confirm(past, False).status_code == 422
    assert confirm(date.today() + timedelta(days=2)).status_code == 400
    assert not updated
    assert confirm(past).json()["stage"] == "postpartum"
    store["m"]["role"] = "dad"
    assert confirm(past).status_code == 403
    assert updated == [("m", past)]
