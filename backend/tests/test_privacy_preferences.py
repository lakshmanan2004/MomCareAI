import asyncio
from unittest.mock import patch

from app.api.v1.endpoints.users import (
    get_privacy_preferences,
    update_privacy_preferences,
)
from app.schemas.privacy import PrivacyPreferencesUpdate
from app.services.sharing_service import SharingService


@patch("app.api.v1.endpoints.users.UserRepository")
def test_privacy_preferences_default_is_private_and_authenticated(mock_repo):
    mock_repo.get_user.return_value = {"uid": "mom-a"}
    result = asyncio.run(get_privacy_preferences({"uid": "mom-a"}))
    assert result["family_sharing"] is True
    assert result["personal_info_visibility"] is False


@patch("app.api.v1.endpoints.users.UserRepository")
def test_privacy_preference_patch_persists_only_to_authenticated_profile(mock_repo):
    mock_repo.get_user.return_value = {"uid": "mom-a", "privacy_preferences": {}}
    mock_repo.update_user.return_value = {
        "privacy_preferences": {
            "family_sharing": False,
            "profile_visibility": True,
            "notification_preferences": True,
            "personal_info_visibility": False,
        }
    }
    result = asyncio.run(
        update_privacy_preferences(
            PrivacyPreferencesUpdate(family_sharing=False),
            {"uid": "mom-a"},
        )
    )
    assert result["family_sharing"] is False
    mock_repo.update_user.assert_called_once_with(
        "mom-a",
        {"privacy_preferences": {
            "family_sharing": False,
            "profile_visibility": True,
            "notification_preferences": True,
            "personal_info_visibility": False,
        }},
    )


@patch("app.services.sharing_service.UserRepository.get_user")
@patch("app.services.sharing_service.SharingRepository.get_permissions")
@patch("app.services.sharing_service.FamilyRepository.get_family")
def test_account_privacy_preference_overrides_family_sharing_permissions(
    mock_family, mock_permissions, mock_user
):
    mock_family.return_value = {
        "family_id": "family-a",
        "mom_uid": "mom-a",
        "dad_uid": "dad-a",
        "mom_account_status": "active",
        "dad_account_status": "active",
        "status": "active",
    }
    mock_permissions.return_value = {
        "pregnancy_profile": True,
        "baby_development": True,
        "appointments": True,
        "mood_updates": True,
        "kick_count": True,
        "health_records": True,
        "nutrition_updates": True,
    }
    mock_user.return_value = {"privacy_preferences": {"family_sharing": False}}

    effective = SharingService.get_permissions(
        "family-a", {"uid": "dad-a", "role": "dad"}
    )

    assert effective and not any(effective.values())
