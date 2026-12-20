from datetime import date, datetime
import re
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator


_PHONE_PATTERN = re.compile(r"^\+?[0-9\s\-()]{7,20}$")
_ALLOWED_PHOTO_URL_PREFIXES = ("https://", "http://", "gs://")


def _normalize_optional_str(value: object) -> object:
    if isinstance(value, str):
        stripped = value.strip()
        return stripped if stripped else None
    return value


def _validate_phone(value: str | None) -> str | None:
    if value is None:
        return None
    if not _PHONE_PATTERN.match(value):
        raise ValueError("Invalid phone number format.")
    digits = [ch for ch in value if ch.isdigit()]
    if len(digits) < 7 or len(digits) > 15:
        raise ValueError("Phone number must contain between 7 and 15 digits.")
    return value


def _validate_date_of_birth(value: date | None) -> date | None:
    if value is None:
        return None
    today = date.today()
    if value > today:
        raise ValueError("Date of birth cannot be in the future.")
    if value.year < 1900:
        raise ValueError("Date of birth is out of valid range.")
    return value


def _validate_photo_url(value: str | None) -> str | None:
    if value is None:
        return None
    if value.lower().startswith("data:"):
        raise ValueError("Binary or data URI photos are not supported; provide a URL reference.")
    if not value.startswith(_ALLOWED_PHOTO_URL_PREFIXES):
        raise ValueError("Profile photo URL must start with https://, http://, or gs://.")
    return value


class _ProfileFieldsMixin(BaseModel):
    # Basic Information
    date_of_birth: date | None = None
    phone_number: str | None = Field(default=None, max_length=20)
    profile_photo_url: str | None = Field(default=None, max_length=500)

    # Personal Preferences
    preferred_language: Literal["en", "ta"] | None = None
    timezone: str | None = Field(default=None, max_length=64)

    # Recurring doctor-visit checklist schedule
    doctor_visit_frequency: Literal["none", "weekly", "monthly"] | None = None
    doctor_visit_start_date: date | None = None

    # Address
    address_line: str | None = Field(default=None, max_length=200)
    city: str | None = Field(default=None, max_length=100)
    state: str | None = Field(default=None, max_length=100)
    postal_code: str | None = Field(default=None, max_length=20)
    country: str | None = Field(default=None, max_length=100)

    # Emergency Contact
    contact_name: str | None = Field(default=None, max_length=80)
    relationship: str | None = Field(default=None, max_length=50)
    contact_phone: str | None = Field(default=None, max_length=20)
    # New format; legacy single-contact fields above remain for migration.
    emergency_contacts: list[dict[str, object]] | None = None

    @field_validator(
        "phone_number",
        "profile_photo_url",
        "timezone",
        "address_line",
        "city",
        "state",
        "postal_code",
        "country",
        "contact_name",
        "relationship",
        "contact_phone",
        mode="before",
    )
    @classmethod
    def normalize_optional_strings(cls, value: object) -> object:
        return _normalize_optional_str(value)

    @field_validator("phone_number", "contact_phone")
    @classmethod
    def validate_phone_fields(cls, value: str | None) -> str | None:
        return _validate_phone(value)

    @field_validator("date_of_birth")
    @classmethod
    def validate_dob(cls, value: date | None) -> date | None:
        return _validate_date_of_birth(value)

    @field_validator("profile_photo_url")
    @classmethod
    def validate_photo_url(cls, value: str | None) -> str | None:
        return _validate_photo_url(value)


class UserProfileCreate(_ProfileFieldsMixin):
    model_config = ConfigDict(extra="forbid")

    display_name: str = Field(
        min_length=2,
        max_length=80,
    )
    role: Literal["mom", "dad"]

    @field_validator("display_name", mode="before")
    @classmethod
    def strip_display_name(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip()
        return value


class UserProfileUpdate(_ProfileFieldsMixin):
    pregnancy_setup_completed: bool = False
    model_config = ConfigDict(extra="forbid")

    display_name: str | None = Field(
        default=None,
        min_length=2,
        max_length=80,
    )

    @field_validator("display_name", mode="before")
    @classmethod
    def validate_display_name_not_null(cls, value: object) -> object:
        if value is None:
            raise ValueError("display_name cannot be null.")
        if isinstance(value, str):
            return value.strip()
        return value


class UserProfileResponse(BaseModel):
    has_profile_photo: bool = False
    actual_delivery_date: date | None = None
    pregnancy_setup_completed: bool = False
    uid: str
    email: str | None = None
    display_name: str
    role: Literal["mom", "dad"]
    family_id: str | None = None
    deletion_status: str = "active"
    created_at: datetime
    updated_at: datetime

    # Basic Information
    date_of_birth: date | None = None
    phone_number: str | None = None
    profile_photo_url: str | None = None

    # Personal Preferences
    preferred_language: Literal["en", "ta"] | None = None
    timezone: str | None = None
    doctor_visit_frequency: Literal["none", "weekly", "monthly"] | None = None
    doctor_visit_start_date: date | None = None

    # Address
    address_line: str | None = None
    city: str | None = None
    state: str | None = None
    postal_code: str | None = None
    country: str | None = None

    # Emergency Contact
    contact_name: str | None = None
    relationship: str | None = None
    contact_phone: str | None = None
    emergency_contacts: list[dict[str, object]] | None = None
