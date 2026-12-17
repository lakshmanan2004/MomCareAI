from datetime import timedelta, timezone
from typing import Literal

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field


class Appointment(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    id: str = Field(pattern=r"^appt_[a-zA-Z0-9_-]{1,80}$")
    doctor_name: str = Field(min_length=1, max_length=120)
    hospital_name: str = Field(min_length=1, max_length=180)
    specialization: str = Field(default="", max_length=120)
    location: str = Field(default="", max_length=300)
    notes: str = Field(default="", max_length=2000)
    date_time: AwareDatetime
    type: Literal["regularCheckup", "ultrasoundScan", "bloodTest", "specialistConsultation", "other"]
    status: Literal["upcoming", "completed", "cancelled"] = "upcoming"
    reminder: Literal["none", "atTime", "minutes15", "minutes30", "hour1", "day1"] = "minutes30"

    def document(self):
        start = self.date_time.astimezone(timezone.utc)
        minutes = {"atTime": 0, "minutes15": 15, "minutes30": 30, "hour1": 60, "day1": 1440}
        scheduled = self.status == "upcoming" and self.reminder in minutes
        return {**self.model_dump(), "date_time": start,
                "remind_at": start - timedelta(minutes=minutes[self.reminder]) if scheduled else None}
