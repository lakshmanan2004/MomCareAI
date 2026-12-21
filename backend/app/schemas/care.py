from datetime import date
from typing import Literal

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field


class CareData(BaseModel):
    model_config = ConfigDict(extra="forbid", str_max_length=6000)


class MemoryPhoto(CareData):
    id: str = Field(pattern=r"^photo_[0-9_]{1,70}$")
    fileName: str


class PregnancyMemoryItem(CareData):
    id: str = Field(min_length=1, max_length=120)
    title: str
    date: date
    category: Literal["pregnancyMilestone", "babyMovement", "doctorVisit", "specialMoment", "personalJournal", "other"]
    description: str
    photos: list[MemoryPhoto] = Field(max_length=30)


class ChecklistTaskItem(CareData):
    id: str = Field(min_length=1, max_length=120)
    title: str
    category: Literal["dailyWellness", "appointments", "babyPreparation", "personalPreparation", "custom"]
    isCompleted: bool
    # Calendar dates for recurring daily wellness completion history.
    completedDates: list[str] = Field(default_factory=list, max_length=3660)


class Memories(CareData):
    memories: list[PregnancyMemoryItem] = Field(max_length=2000)
    tasks: list[ChecklistTaskItem] = Field(max_length=2000)
    # Appointment recurrence metadata used by the mobile checklist.
    appointmentFrequency: Literal["none", "weekly", "monthly"] = "none"
    appointmentStartDate: date | None = None


class DeliveryChecklistItem(CareData):
    id: str = Field(min_length=1, max_length=120)
    title: str
    section: Literal["hospitalBag", "importantDocuments"]
    isCompleted: bool


class DeliveryEmergencyContact(CareData):
    id: str = Field(min_length=1, max_length=120)
    name: str
    relationship: str
    phoneNumber: str


class BirthPlanData(CareData):
    preferredHospital: str
    doctorName: str
    emergencyContactDetails: str
    birthPreferences: str
    additionalNotes: str


class Delivery(CareData):
    items: list[DeliveryChecklistItem] = Field(max_length=2000)
    contacts: list[DeliveryEmergencyContact] = Field(max_length=2000)
    birthPlan: BirthPlanData


class RecoveryCheckIn(CareData):
    id: str = Field(min_length=1, max_length=120)
    recordedAt: AwareDatetime
    wellbeing: str
    energyLevel: str
    sleepQuality: str
    mood: str
    notes: str


class RecoveryJournalEntry(CareData):
    id: str = Field(min_length=1, max_length=120)
    recordedAt: AwareDatetime
    title: str
    notes: str


class BabyCareRecord(CareData):
    id: str = Field(min_length=1, max_length=120)
    type: Literal["feeding", "diaper", "sleep", "bathing", "general"]
    recordedAt: AwareDatetime
    details: str
    notes: str


class VaccinationRecord(CareData):
    id: str = Field(min_length=1, max_length=120)
    vaccineName: str
    scheduledDate: date
    actualDate: date | None = None
    notes: str
    status: Literal["upcoming", "completed", "skipped"]


class Postpartum(CareData):
    checkIns: list[RecoveryCheckIn] = Field(max_length=2000)
    journalEntries: list[RecoveryJournalEntry] = Field(max_length=2000)
    babyCareRecords: list[BabyCareRecord] = Field(max_length=2000)
    vaccinations: list[VaccinationRecord] = Field(max_length=2000)
    babyName: str = Field(max_length=100)


class MealEntry(CareData):
    id: str = Field(min_length=1, max_length=120)
    slot: Literal["breakfast", "lunch", "eveningSnacks", "dinner"]
    title: str
    mealTime: AwareDatetime
    notes: str
    isCompleted: bool


class WaterIntakeEntry(CareData):
    id: str = Field(min_length=1, max_length=120)
    glasses: int = Field(ge=0, le=1440)
    recordedAt: AwareDatetime


class ExerciseSessionEntry(CareData):
    id: str = Field(min_length=1, max_length=120)
    category: Literal["walking", "prenatalYoga", "breathingExercises", "gentleStretching", "relaxation"]
    activityName: str
    durationMinutes: int = Field(ge=0, le=1440)
    completedAt: AwareDatetime
    notes: str


class MoodJournalEntry(CareData):
    id: str = Field(min_length=1, max_length=120)
    moodId: str
    emoji: str
    label: str
    recordedAt: AwareDatetime
    notes: str


class KickSessionRecord(CareData):
    id: str = Field(min_length=1, max_length=120)
    startedAt: AwareDatetime
    endedAt: AwareDatetime
    kickTimestamps: list[AwareDatetime] = Field(max_length=3000)


class DoctorQuestionItem(CareData):
    id: str = Field(min_length=1, max_length=120)
    question: str
    createdAt: AwareDatetime
    doctorAnswer: str
    isAnswered: bool


class Wellness(CareData):
    mealEntries: list[MealEntry] = Field(max_length=2000)
    waterEntries: list[WaterIntakeEntry] = Field(max_length=2000)
    exerciseSessions: list[ExerciseSessionEntry] = Field(max_length=2000)
    moodEntries: list[MoodJournalEntry] = Field(max_length=2000)
    kickSessions: list[KickSessionRecord] = Field(max_length=2000)
    doctorQuestions: list[DoctorQuestionItem] = Field(max_length=2000)
    waterTarget: int = Field(ge=1, le=100)
    defaultReminder: Literal["none","atTime","minutes15","minutes30","hour1","day1"]


class BabyNameEntry(CareData):
    id: str = Field(min_length=1, max_length=120)
    name: str = Field(min_length=1, max_length=120)
    meaning: str = Field(default="", max_length=300)
    gender: Literal["girl", "boy", "unisex"]
    isFavorite: bool = False
    isCustom: bool = True


class BabyNames(CareData):
    names: list[BabyNameEntry] = Field(default_factory=list, max_length=500)
