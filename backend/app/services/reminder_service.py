from fastapi import HTTPException

from app.repositories.reminder_repository import ReminderRepository


class ReminderService:
    @staticmethod
    def list_for(uid):
        return sorted(ReminderRepository.all(uid), key=lambda item: item["remind_at"])

    @staticmethod
    def save(uid, reminder, existing_id=None):
        data = reminder.document()
        if existing_id is not None:
            if existing_id != reminder.id or not ReminderRepository.update(uid, data):
                raise HTTPException(404, "Reminder not found.")
        elif not ReminderRepository.create(uid, data):
            raise HTTPException(409, "This reminder was already saved. Refresh and try again.")
        return data
