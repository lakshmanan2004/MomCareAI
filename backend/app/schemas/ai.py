from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator


PortalRole = Literal["mom", "dad"]
ChatMessageRole = Literal["user", "assistant"]
SupportedLanguage = Literal["en", "ta"]


def _strip_non_empty(value: object, field_name: str) -> object:
    if isinstance(value, str):
        stripped = value.strip()
        if not stripped:
            raise ValueError(f"{field_name} cannot be empty.")
        return stripped
    return value


class AIChatMessage(BaseModel):
    model_config = ConfigDict(extra="forbid")

    message_id: str | None = Field(default=None, min_length=1, max_length=120)
    role: ChatMessageRole
    content: str = Field(min_length=1, max_length=4000)
    language: SupportedLanguage = "en"
    timestamp: datetime

    @field_validator("content", mode="before")
    @classmethod
    def validate_content(cls, value: object) -> object:
        return _strip_non_empty(value, "content")


class AIChatRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    conversation_id: str | None = Field(default=None, min_length=1, max_length=120)
    message: str = Field(min_length=1, max_length=2000)
    language: SupportedLanguage = "en"
    pregnancy_week: int | None = Field(default=None, ge=1, le=45)
    utc_offset: int | None = Field(default=None, ge=-720, le=840)

    @field_validator("conversation_id", mode="before")
    @classmethod
    def normalize_conversation_id(cls, value: object) -> object:
        if isinstance(value, str):
            stripped = value.strip()
            return stripped if stripped else None
        return value

    @field_validator("message", mode="before")
    @classmethod
    def validate_message(cls, value: object) -> object:
        return _strip_non_empty(value, "message")


class AIConversationMetadata(BaseModel):
    conversation_id: str
    uid: str
    portal_role: PortalRole
    language: SupportedLanguage
    title: str
    last_message_preview: str = ""
    message_count: int = Field(default=0, ge=0)
    created_at: datetime
    updated_at: datetime


class AIChatResponse(BaseModel):
    success: bool = True
    conversation: AIConversationMetadata
    user_message: AIChatMessage
    assistant_message: AIChatMessage
    follow_ups: list[str] = Field(default_factory=list, max_length=5)


class AIConversationDetail(BaseModel):
    conversation: AIConversationMetadata
    messages: list[AIChatMessage]
    total_messages: int = Field(default=0, ge=0)
    has_more: bool = False


class AIConversationListResponse(BaseModel):
    success: bool = True
    conversations: list[AIConversationMetadata]
    next_cursor: str | None = None
    has_more: bool = False


class AIConversationRenameRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    title: str = Field(min_length=1, max_length=120)

    @field_validator("title", mode="before")
    @classmethod
    def validate_title(cls, value: object) -> object:
        return _strip_non_empty(value, "title")


class AIDietReviewRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    period: Literal["weekly", "monthly"] = "weekly"
    language: SupportedLanguage = "en"
    days_logged: int = Field(default=0, ge=0, le=31)
    total_meals: int = Field(default=0, ge=0, le=500)
    meals_by_slot: dict[str, int] = Field(default_factory=dict)
    sample_meals: list[str] = Field(default_factory=list, max_length=30)
    avg_water_glasses: float = Field(default=0.0, ge=0.0, le=50.0)
    water_target_glasses: int = Field(default=8, ge=1, le=30)
    days_hit_water_target: int = Field(default=0, ge=0, le=31)


class AIDietReviewResponse(BaseModel):
    success: bool = True
    period: Literal["weekly", "monthly"]
    language: SupportedLanguage
    review: str
    disclaimer: str


class AIDoctorQuestionsRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    language: SupportedLanguage = "en"
    recent_moods: list[str] = Field(default_factory=list, max_length=15)
    recent_vitals: list[str] = Field(default_factory=list, max_length=15)
    kick_sessions_count: int = Field(default=0, ge=0, le=200)
    upcoming_appointment_title: str | None = Field(default=None, max_length=120)


class AIDoctorQuestionsResponse(BaseModel):
    success: bool = True
    language: SupportedLanguage
    questions: list[str] = Field(default_factory=list, max_length=6)
    disclaimer: str


class AIExplainRecordRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    record_id: str = Field(min_length=1, max_length=120)
    language: SupportedLanguage = "en"


class AIExplainRecordResponse(BaseModel):
    success: bool = True
    record_id: str
    language: SupportedLanguage
    explanation: str
    used_attachment: bool = False
    disclaimer: str


class AIWellnessCheckinRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    language: SupportedLanguage = "en"
    recent_moods: list[str] = Field(default_factory=list, max_length=30)
    exercise_sessions_count: int = Field(default=0, ge=0, le=100)
    avg_water_glasses: float = Field(default=0.0, ge=0.0, le=50.0)
    water_target_glasses: int = Field(default=8, ge=1, le=30)


class AIWellnessCheckinResponse(BaseModel):
    success: bool = True
    language: SupportedLanguage
    summary: str
    disclaimer: str


class AIVitalsTrendRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    language: SupportedLanguage = "en"
    recent_vitals: list[str] = Field(default_factory=list, max_length=30)
    kick_sessions: list[str] = Field(default_factory=list, max_length=20)


class AIVitalsTrendResponse(BaseModel):
    success: bool = True
    language: SupportedLanguage
    summary: str
    disclaimer: str


class AIPartnerBriefRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    language: SupportedLanguage = "en"


class AIPartnerBriefResponse(BaseModel):
    success: bool = True
    language: SupportedLanguage
    brief: str
    has_shared_context: bool = False
    disclaimer: str


class AIPostpartumSummaryRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    language: SupportedLanguage = "en"
    recovery_day: int | None = Field(default=None, ge=0, le=365)
    checkins_count: int = Field(default=0, ge=0, le=500)
    feeding_logs_count: int = Field(default=0, ge=0, le=500)
    sleep_logs_count: int = Field(default=0, ge=0, le=500)
    diaper_logs_count: int = Field(default=0, ge=0, le=500)
    completed_vaccines_count: int = Field(default=0, ge=0, le=100)
    recent_notes: list[str] = Field(default_factory=list, max_length=20)


class AIPostpartumSummaryResponse(BaseModel):
    success: bool = True
    language: SupportedLanguage
    summary: str
    disclaimer: str
