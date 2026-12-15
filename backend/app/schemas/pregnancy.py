from datetime import date, datetime
from pydantic import BaseModel, Field, model_validator


class PregnancyProfileCreate(BaseModel):
    last_menstrual_period: date
    expected_due_date: date | None = None
    baby_nickname: str | None = Field(
        default=None,
        max_length=50
    )

    @model_validator(mode="after")
    def validate_dates(self):
        if (
            self.expected_due_date
            and self.expected_due_date < self.last_menstrual_period
        ):
            raise ValueError(
                "Expected due date cannot be before the last menstrual period."
            )

        return self


class PregnancyProfileUpdate(BaseModel):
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


class PregnancyProfileResponse(BaseModel):
    family_id: str
    last_menstrual_period: date
    expected_due_date: date | None = None
    baby_nickname: str | None = None
    created_at: datetime
    updated_at: datetime
    pregnancy_progress: PregnancyProgressResponse


class PregnancyProfileResponseWrapper(BaseModel):
    success: bool = True
    profile: PregnancyProfileResponse