from datetime import timezone

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field


class Reminder(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)

    id: str = Field(pattern=r"^rem_[a-zA-Z0-9_-]{1,80}$")
    title: str = Field(min_length=1, max_length=120)
    note: str = Field(default="", max_length=500)
    remind_at: AwareDatetime
    completed: bool = False

    def document(self) -> dict:
        return {
            **self.model_dump(),
            "remind_at": self.remind_at.astimezone(timezone.utc),
        }
