from datetime import datetime, timedelta, timezone
import math
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


VitalType = Literal[
    "weight",
    "blood_pressure",
    "blood_sugar",
    "heart_rate",
    "temperature",
    "other",
]

SUPPORTED_VITAL_UNITS: dict[str, set[str]] = {
    "weight": {"kg", "lb"},
    "blood_pressure": {"mmHg"},
    "blood_sugar": {"mg/dL", "mmol/L"},
    "heart_rate": {"bpm"},
    "temperature": {"°F", "°C", "F", "C"},
}


def _validate_recorded_at(value: datetime) -> datetime:
    if value.tzinfo is None or value.utcoffset() is None:
        raise ValueError("recorded_at must include timezone information.")
    utc_val = value.astimezone(timezone.utc)
    if utc_val < datetime(1950, 1, 1, tzinfo=timezone.utc):
        raise ValueError("recorded_at cannot be earlier than 1950-01-01.")
    if utc_val > datetime.now(timezone.utc) + timedelta(minutes=15):
        raise ValueError("recorded_at cannot be in the future.")
    return utc_val


def validate_vital_measurement(
    *,
    vital_type: str,
    unit: str,
    numeric_value: float | None,
    systolic: int | None,
    diastolic: int | None,
    text_value: str | None,
) -> None:
    if vital_type != "other":
        allowed_units = SUPPORTED_VITAL_UNITS[vital_type]
        if unit not in allowed_units:
            raise ValueError(
                f"Unsupported unit '{unit}' for vital_type '{vital_type}'."
            )

    if numeric_value is not None and not math.isfinite(numeric_value):
        raise ValueError("numeric_value must be a finite number.")

    if vital_type == "blood_pressure":
        if systolic is None or diastolic is None:
            raise ValueError(
                "Both systolic and diastolic are required for blood_pressure."
            )
        if numeric_value is not None or text_value is not None:
            raise ValueError(
                "Use systolic and diastolic instead of numeric_value/text_value for blood_pressure."
            )
        if not (40 <= systolic <= 300):
            raise ValueError("systolic must be between 40 and 300 mmHg.")
        if not (20 <= diastolic <= 200):
            raise ValueError("diastolic must be between 20 and 200 mmHg.")
        if systolic <= diastolic:
            raise ValueError("systolic must be greater than diastolic.")
        return

    if systolic is not None or diastolic is not None:
        raise ValueError(
            "systolic and diastolic are only valid for blood_pressure."
        )

    if vital_type == "weight":
        if numeric_value is None:
            raise ValueError("numeric_value is required for weight.")
        if unit == "kg" and not (20.0 <= numeric_value <= 300.0):
            raise ValueError("weight in kg must be between 20 and 300.")
        if unit == "lb" and not (44.0 <= numeric_value <= 660.0):
            raise ValueError("weight in lb must be between 44 and 660.")
    elif vital_type == "blood_sugar":
        if numeric_value is None:
            raise ValueError("numeric_value is required for blood_sugar.")
        if unit == "mg/dL" and not (20.0 <= numeric_value <= 800.0):
            raise ValueError("blood_sugar in mg/dL must be between 20 and 800.")
        if unit == "mmol/L" and not (1.1 <= numeric_value <= 45.0):
            raise ValueError("blood_sugar in mmol/L must be between 1.1 and 45.0.")
    elif vital_type == "heart_rate":
        if numeric_value is None:
            raise ValueError("numeric_value is required for heart_rate.")
        if not (30.0 <= numeric_value <= 250.0):
            raise ValueError("heart_rate must be between 30 and 250 bpm.")
    elif vital_type == "temperature":
        if numeric_value is None:
            raise ValueError("numeric_value is required for temperature.")
        if unit in {"°F", "F"} and not (90.0 <= numeric_value <= 110.0):
            raise ValueError("temperature in °F must be between 90 and 110.")
        if unit in {"°C", "C"} and not (32.0 <= numeric_value <= 43.5):
            raise ValueError("temperature in °C must be between 32.0 and 43.5.")
    elif vital_type == "other":
        if numeric_value is None and not (text_value and text_value.strip()):
            raise ValueError(
                "Either numeric_value or text_value is required for vital_type 'other'."
            )


class VitalCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    vital_type: VitalType
    numeric_value: float | None = None
    systolic: int | None = None
    diastolic: int | None = None
    text_value: str | None = Field(default=None, max_length=120)
    unit: str = Field(default="", max_length=30)
    recorded_at: datetime
    notes: str = Field(default="", max_length=1000)

    @field_validator("unit", "notes", mode="before")
    @classmethod
    def strip_strings(cls, value: object) -> object:
        if value is None:
            return ""
        if isinstance(value, str):
            return value.strip()
        return value

    @field_validator("text_value", mode="before")
    @classmethod
    def strip_text_value(cls, value: object) -> object:
        if value is None:
            return None
        if isinstance(value, str):
            stripped = value.strip()
            return stripped if stripped else None
        return value

    @field_validator("recorded_at")
    @classmethod
    def check_recorded_at(cls, value: datetime) -> datetime:
        return _validate_recorded_at(value)

    @model_validator(mode="after")
    def validate_measurement(self):
        validate_vital_measurement(
            vital_type=self.vital_type,
            unit=self.unit,
            numeric_value=self.numeric_value,
            systolic=self.systolic,
            diastolic=self.diastolic,
            text_value=self.text_value,
        )
        return self


class VitalUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    vital_type: VitalType | None = None
    numeric_value: float | None = None
    systolic: int | None = None
    diastolic: int | None = None
    text_value: str | None = Field(default=None, max_length=120)
    unit: str | None = Field(default=None, max_length=30)
    recorded_at: datetime | None = None
    notes: str | None = Field(default=None, max_length=1000)

    @field_validator("unit", "notes", mode="before")
    @classmethod
    def strip_optional_strings(cls, value: object) -> object:
        if isinstance(value, str):
            return value.strip()
        return value

    @field_validator("text_value", mode="before")
    @classmethod
    def strip_text_value(cls, value: object) -> object:
        if value is None:
            return None
        if isinstance(value, str):
            stripped = value.strip()
            return stripped if stripped else None
        return value

    @field_validator("recorded_at")
    @classmethod
    def check_recorded_at(cls, value: datetime | None) -> datetime | None:
        if value is None:
            return None
        return _validate_recorded_at(value)

    @model_validator(mode="after")
    def validate_non_empty(self):
        has_updates = any(
            field is not None
            for field in (
                self.vital_type,
                self.numeric_value,
                self.systolic,
                self.diastolic,
                self.text_value,
                self.unit,
                self.recorded_at,
                self.notes,
            )
        )
        if not has_updates:
            raise ValueError("At least one field must be provided for update.")
        return self


class VitalResponse(BaseModel):
    vital_id: str
    owner_uid: str
    family_id: str | None = None
    vital_type: VitalType
    numeric_value: float | None = None
    systolic: int | None = None
    diastolic: int | None = None
    text_value: str | None = None
    unit: str = ""
    recorded_at: datetime
    notes: str = ""
    is_deleted: bool = False
    deleted_at: datetime | None = None
    created_at: datetime
    updated_at: datetime


class VitalListResponse(BaseModel):
    success: bool = True
    vitals: list[VitalResponse]
    total_count: int = Field(default=0, ge=0)
    next_cursor: str | None = None
    has_more: bool = False
