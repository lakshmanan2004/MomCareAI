from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class DeviceTokenRegistration(BaseModel):
    model_config = ConfigDict(extra="forbid")

    token: str = Field(min_length=20, max_length=4096)
    platform: Literal["android", "ios", "web"]


class DeviceTokenResponse(BaseModel):
    success: bool = True
    token_registered: bool = True
