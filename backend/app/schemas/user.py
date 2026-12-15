
from datetime import datetime, timezone
from typing import Literal

from pydantic import BaseModel, Field


class UserProfileCreate(BaseModel):
    display_name: str = Field(
        min_length=2,
        max_length=80
    )

    role: Literal["mom", "dad"]


class UserProfileResponse(BaseModel):
    uid: str
    email: str | None = None
    display_name: str
    role: Literal["mom", "dad"]
    created_at: datetime
    updated_at: datetime


class UserProfileUpdate(BaseModel):
    display_name: str = Field(
        min_length=2,
        max_length=80
    )