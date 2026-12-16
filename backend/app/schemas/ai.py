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
