from pydantic import BaseModel


class SharingPermissions(BaseModel):
    baby_development: bool = False
    appointments: bool = False
    mood_updates: bool = False
    kick_count: bool = False
    health_records: bool = False
    nutrition_updates: bool = False
    pregnancy_profile: bool = False


class SharingPermissionsUpdate(BaseModel):
    baby_development: bool | None = None
    appointments: bool | None = None
    mood_updates: bool | None = None
    kick_count: bool | None = None
    health_records: bool | None = None
    nutrition_updates: bool | None = None
    pregnancy_profile: bool | None = None