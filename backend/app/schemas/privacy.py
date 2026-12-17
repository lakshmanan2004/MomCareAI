from pydantic import BaseModel, ConfigDict


class PrivacyPreferences(BaseModel):
    family_sharing: bool = True
    profile_visibility: bool = True
    notification_preferences: bool = True
    personal_info_visibility: bool = False

    model_config = ConfigDict(extra="forbid")


class PrivacyPreferencesUpdate(BaseModel):
    family_sharing: bool | None = None
    profile_visibility: bool | None = None
    notification_preferences: bool | None = None
    personal_info_visibility: bool | None = None

    model_config = ConfigDict(extra="forbid")
