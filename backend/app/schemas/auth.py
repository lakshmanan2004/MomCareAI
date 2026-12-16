from typing import Literal

from pydantic import BaseModel


class VerificationStatusResponse(BaseModel):
    uid: str
    email: str | None = None
    email_verified: bool
    disabled: bool = False
    needs_token_refresh: bool = False


class SendVerificationEmailResponse(BaseModel):
    success: bool
    message: str
    email: str
    email_verified: bool
    delivery_method: Literal["smtp", "brevo", "dev_link", "already_verified"]
    verification_link: str | None = None


class VerificationRefreshResponse(BaseModel):
    success: bool
    message: str
    uid: str
    email: str | None = None
    email_verified: bool
    token_email_verified: bool
    token_refreshed: bool


class LogoutResponse(BaseModel):
    success: bool
    message: str
    uid: str
