from datetime import datetime
from typing import Literal

from pydantic import BaseModel, EmailStr, Field


class FamilyCreate(BaseModel):
    partner_email: EmailStr | None = None


class FamilyResponse(BaseModel):
    family_id: str
    mom_uid: str
    dad_uid: str | None = None
    status: Literal["pending", "active"]
    created_at: datetime


class FamilyInvitationResponse(BaseModel):
    invitation_id: str
    family_id: str
    partner_email: EmailStr
    status: Literal["pending", "accepted", "expired", "rejected"]