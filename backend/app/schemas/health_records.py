from datetime import date, datetime, timedelta, timezone
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


HealthRecordCategory = Literal[
    "lab_reports",
    "ultrasound_scan_reports",
    "prescriptions",
    "doctor_visit_notes",
    "blood_test_reports",
    "other_documents",
]

AttachmentFileType = Literal[
    "IMAGE",
    "JPG",
    "JPEG",
    "PNG",
    "WEBP",
    "PDF",
]

MAX_ATTACHMENT_BYTES = 20 * 1024 * 1024


def _strip_required(value: object, field_name: str) -> object:
    if isinstance(value, str):
        stripped = value.strip()
        if not stripped:
            raise ValueError(f"{field_name} cannot be empty.")
        return stripped
    return value


def _strip_optional(value: object) -> object:
    if isinstance(value, str):
        return value.strip()
    return value


def _validate_record_date(value: date) -> date:
    if value < date(1950, 1, 1):
        raise ValueError("record_date cannot be earlier than 1950-01-01.")
    max_allowed = datetime.now(timezone.utc).date() + timedelta(days=1)
    if value > max_allowed:
        raise ValueError("record_date cannot be in the future.")
    return value


class AttachmentMetadata(BaseModel):
    model_config = ConfigDict(extra="forbid")

    file_name: str = Field(min_length=1, max_length=255)
    file_type: AttachmentFileType
    content_type: str | None = Field(default=None, min_length=3, max_length=100)
    size_bytes: int | None = Field(default=None, ge=1, le=MAX_ATTACHMENT_BYTES)
    storage_path: str | None = Field(default=None, min_length=1, max_length=500)

    @field_validator("file_name", mode="before")
    @classmethod
    def validate_file_name(cls, value: object) -> object:
        return _strip_required(value, "file_name")

    @field_validator("storage_path", mode="before")
    @classmethod
    def validate_storage_path(cls, value: object) -> object:
        if value is None:
            return None
        if isinstance(value, str):
            stripped = value.strip()
            if not stripped:
                return None
            lower = stripped.lower()
            if (
                lower.startswith("http://")
                or lower.startswith("https://")
                or lower.startswith("data:")
                or ".." in stripped
            ):
                raise ValueError(
                    "storage_path must be an internal storage reference, not a public URL or data URI."
                )
            return stripped
        return value


class HealthRecordCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=160)
    category: HealthRecordCategory
    record_date: date
    doctor_or_hospital: str = Field(default="", max_length=160)
    description: str = Field(default="", max_length=2000)
    attachment: AttachmentMetadata | None = None

    @field_validator("title", mode="before")
    @classmethod
    def validate_title(cls, value: object) -> object:
        return _strip_required(value, "title")

    @field_validator("doctor_or_hospital", "description", mode="before")
    @classmethod
    def normalize_optional_text(cls, value: object) -> object:
        if value is None:
            return ""
        return _strip_optional(value)

    @field_validator("record_date")
    @classmethod
    def check_record_date(cls, value: date) -> date:
        return _validate_record_date(value)


class HealthRecordUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str | None = Field(default=None, min_length=1, max_length=160)
    category: HealthRecordCategory | None = None
    record_date: date | None = None
    doctor_or_hospital: str | None = Field(default=None, max_length=160)
    description: str | None = Field(default=None, max_length=2000)
    attachment: AttachmentMetadata | None = None
    clear_attachment: bool = False

    @field_validator("title", mode="before")
    @classmethod
    def validate_title(cls, value: object) -> object:
        if value is None:
            return None
        return _strip_required(value, "title")

    @field_validator("doctor_or_hospital", "description", mode="before")
    @classmethod
    def normalize_optional_text(cls, value: object) -> object:
        return _strip_optional(value)

    @field_validator("record_date")
    @classmethod
    def check_record_date(cls, value: date | None) -> date | None:
        if value is None:
            return None
        return _validate_record_date(value)

    @model_validator(mode="after")
    def validate_update_payload(self):
        if self.clear_attachment and self.attachment is not None:
            raise ValueError("Cannot both set and clear attachment.")
        has_updates = any(
            field is not None
            for field in (
                self.title,
                self.category,
                self.record_date,
                self.doctor_or_hospital,
                self.description,
                self.attachment,
            )
        )
        if not has_updates and not self.clear_attachment:
            raise ValueError("At least one field must be provided for update.")
        return self


class HealthRecordAnalyzeRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    language: Literal["en", "ta"] = "en"
    force: bool = False


class HealthRecordExtractedValue(BaseModel):
    label: str = Field(min_length=1, max_length=80)
    value: str = Field(min_length=1, max_length=80)
    unit: str = Field(default="", max_length=32)
    meaning: str = Field(default="", max_length=220)
    status: Literal["normal", "high", "low", "attention", "info"] = "info"


class HealthRecordFollowUpDate(BaseModel):
    date: date
    label: str = Field(min_length=1, max_length=120)


class HealthRecordAIAnalysis(BaseModel):
    summary: str = Field(min_length=1, max_length=2000)
    key_values: list[HealthRecordExtractedValue] = Field(default_factory=list)
    flags_to_discuss: list[str] = Field(default_factory=list)
    suggested_questions: list[str] = Field(default_factory=list)
    follow_up_dates: list[HealthRecordFollowUpDate] = Field(default_factory=list)
    mentioned_medications: list[str] = Field(default_factory=list)
    disclaimer: str = Field(min_length=1, max_length=500)
    language: Literal["en", "ta"] = "en"
    analyzed_at: datetime
    has_urgent_warning: bool = False


class HealthRecordResponse(BaseModel):
    record_id: str
    owner_uid: str | None = None
    family_id: str | None = None
    title: str
    category: HealthRecordCategory
    record_date: date
    doctor_or_hospital: str = ""
    description: str = ""
    attachment: AttachmentMetadata | None = None
    ai_analysis: HealthRecordAIAnalysis | None = None
    is_deleted: bool = False
    deleted_at: datetime | None = None
    created_at: datetime
    updated_at: datetime


class HealthRecordListResponse(BaseModel):
    success: bool = True
    records: list[HealthRecordResponse]
    total_count: int = Field(default=0, ge=0)
    next_cursor: str | None = None
    has_more: bool = False
