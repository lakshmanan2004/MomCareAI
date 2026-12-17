import asyncio
from unittest.mock import patch

from app.api.v1.endpoints.users import (
    get_privacy_preferences,
    update_privacy_preferences,
)
from app.schemas.privacy import PrivacyPreferencesUpdate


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
