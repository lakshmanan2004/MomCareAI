from typing import Literal
from datetime import date, datetime
from pydantic import BaseModel, Field, model_validator


class PregnancySetupDetails(BaseModel):
    pregnancy_type: Literal["singleton", "twins", "triplets", "notSure"] | None = None
    pregnancy_confirmation: Literal["homeTest", "doctorOrScan", "notYetConfirmed"] | None = None
    is_first_pregnancy: bool | None = None
    notes: str | None = Field(default=None, max_length=2000)


class DeliveryConfirmation(BaseModel):
    actual_delivery_date: date
    confirmed: Literal[True]


class PregnancyProfileCreate(BaseModel):
    setup_details: PregnancySetupDetails | None = None
    last_menstrual_period: date | None = None
    expected_due_date: date | None = None
    baby_nickname: str | None = Field(
        default=None,
        max_length=50
    )

    @model_validator(mode="after")
    def validate_dates(self):
        if not self.expected_due_date and not self.last_menstrual_period:
            raise ValueError("Provide a date or skip pregnancy setup.")
        if (
            self.expected_due_date
            and self.last_menstrual_period
            and self.expected_due_date <= self.last_menstrual_period
        ):
            raise ValueError(
                "Expected due date must be after the last menstrual period."
            )

        return self


class PregnancyProfileUpdate(BaseModel):
    setup_details: PregnancySetupDetails | None = None
    last_menstrual_period: date | None = None
    expected_due_date: date | None = None
    baby_nickname: str | None = Field(
        default=None,
        max_length=50
    )


class PregnancyProgressResponse(BaseModel):
    gestational_days: int
    pregnancy_week: int
    remaining_days: int
    day_in_week: int
    trimester: int
    days_past_due: int = 0
    progress: float


class PregnancyProfileResponse(BaseModel):
    actual_delivery_date: date | None = None
    family_id: str
    due_date_override: bool = False
    setup_details: PregnancySetupDetails | None = None
    last_menstrual_period: date | None = None
    expected_due_date: date | None = None
    baby_nickname: str | None = None
    created_at: datetime
    updated_at: datetime
    pregnancy_progress: PregnancyProgressResponse


class PregnancyProfileResponseWrapper(BaseModel):
    success: bool = True
    profile: PregnancyProfileResponse
