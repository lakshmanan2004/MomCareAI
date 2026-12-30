from datetime import date, datetime, timedelta, timezone
from unittest.mock import MagicMock, patch

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from app.repositories.family_repository import FamilyRepository
from app.repositories.pregnancy_repository import PregnancyRepository
from app.schemas.pregnancy import PregnancyProfileCreate, PregnancyProfileUpdate
from app.services.pregnancy_service import PregnancyService


@pytest.mark.parametrize("days", [0, 1, 97, 98, 195, 196, 279, 280, 281, 302])
def test_leap_and_trimester_boundaries(days):
    start = date(2024, 2, 29)
    assert PregnancyService.calculate_expected_due_date(start) == date(2024, 12, 5)
    result = PregnancyService.calculate_pregnancy_progress(start, today=start + timedelta(days=days))
    assert result == dict(gestational_days=days, pregnancy_week=days // 7, day_in_week=days % 7,
                          remaining_days=max(0, 280 - days), progress=min(1, days / 280),
                          trimester=1 if days < 98 else 2 if days < 196 else 3,
                          days_past_due=max(0, days - 280),
                          is_overdue=days > 280,
                          needs_date_review=days > 315)


def test_due_only_and_override():
    due = date(2024, 12, 12)
    assert PregnancyProfileCreate(expected_due_date=due).last_menstrual_period is None
    for period in (None, date(2024, 2, 29)):
        result = PregnancyService.calculate_pregnancy_progress(period, due, date(2024, 12, 5))
        assert result["pregnancy_week"] == 39
    with pytest.raises(ValidationError):
        PregnancyProfileCreate(expected_due_date="2023-02-29")
    with pytest.raises(HTTPException):
        PregnancyService.calculate_pregnancy_progress(None, due, date(2024, 1, 1))


def test_equal_lmp_and_edd_are_rejected():
    with pytest.raises(ValidationError):
        PregnancyProfileCreate(
            last_menstrual_period=date(2026, 9, 19),
            expected_due_date=date(2026, 9, 19),
        )
    with pytest.raises(HTTPException):
        PregnancyService.calculate_pregnancy_progress(
            date(2026, 9, 19), date(2026, 9, 19), date(2026, 9, 19)
        )


@pytest.mark.parametrize(
    ("lmp", "edd"),
    [
        (date(2026, 9, 19), date(2027, 6, 26)),
        (date(2026, 12, 18), date(2027, 9, 24)),
        (date(2027, 1, 1), date(2027, 10, 8)),
        (date(2028, 2, 29), date(2028, 12, 5)),
        (date(2026, 12, 31), date(2027, 10, 7)),
    ],
)
def test_standard_edd_calendar_dates(lmp, edd):
    assert PregnancyService.calculate_expected_due_date(lmp) == edd


def test_update_recalculates_and_preserves_override(monkeypatch):
    profile = {"last_menstrual_period": "2024-01-01", "expected_due_date": "2024-10-07"}
    monkeypatch.setattr(PregnancyService, "verify_family", lambda *args: {"mom_uid": "m"})
    monkeypatch.setattr(PregnancyRepository, "get_profile", lambda fid: profile)
    monkeypatch.setattr(PregnancyRepository, "update_profile", lambda fid, data: profile.update(data) or profile)
    def change(**data):
        PregnancyService.update_profile("f", {"uid": "m", "role": "mom"}, PregnancyProfileUpdate(**data))
    change(last_menstrual_period="2024-02-29")
    assert profile["expected_due_date"] == "2024-12-05"
    change(expected_due_date="2024-12-12")
    change(last_menstrual_period="2024-03-01")
    assert profile["expected_due_date"] == "2024-12-12"


@pytest.fixture
def db():
    with patch("app.repositories.family_repository.get_firestore_client") as client, patch(
        "app.repositories.family_repository.firestore.transactional", lambda fn: fn
    ):
        yield client.return_value


def test_duplicate_invite_blocks_writes(db):
    doc = MagicMock()
    doc.to_dict.return_value = {"expires_at": datetime.now(timezone.utc) + timedelta(days=1)}
    db.collection.return_value.where.return_value.where.return_value.stream.return_value = [doc]
    db.collection.return_value.document.return_value.get.return_value.to_dict.return_value = {"role": "mom"}
    assert FamilyRepository.create_family("m", "dad@example.com") is None
    assert not db.transaction.return_value.mock_calls


@pytest.mark.parametrize("accept", [True, False])
def test_expiry_and_wrong_recipient_at_commit(db, accept):
    doc = db.collection.return_value.document.return_value.get.return_value
    doc.to_dict.return_value = {"status": "pending", "partner_email": "dad@example.com",
                                "expires_at": datetime.now(timezone.utc)}
    assert FamilyRepository._respond("i", "d", "other@example.com", accept) is None
    tx = db.transaction.return_value
    tx.update.assert_not_called()
    assert FamilyRepository._respond("i", "d", "dad@example.com", accept) is None
    assert tx.update.call_count == 1
    assert tx.update.call_args.args[1]["status"] == "expired"


def test_unlink_revokes_consent_and_preserves_mom(db):
    family = MagicMock()
    family.get.return_value.to_dict.return_value = {"mom_uid": "m", "dad_uid": "d", "status": "active"}
    dad = MagicMock()
    dad.get.return_value.to_dict.return_value = {"family_id": "f"}
    permissions = MagicMock()
    db.collection.return_value.document.side_effect = [family, family, dad, permissions]
    assert not FamilyRepository.unlink("f", "other")
    tx = db.transaction.return_value
    tx.update.assert_not_called()
    assert FamilyRepository.unlink("f", "d")
    assert tx.update.call_args_list[0].args[1]["dad_uid"] is None
    assert tx.update.call_args_list[1].args[1]["family_id"] is None
    tx.delete.assert_called_once_with(permissions)


def test_opposite_sides_of_local_midnight():
    instant = datetime(2024, 3, 1, 0, 30, tzinfo=timezone.utc)
    with patch("app.services.pregnancy_service.datetime") as clock:
        clock.now.side_effect = lambda zone: instant.astimezone(zone)
        data = {"last_menstrual_period": "2024-02-29"}
        assert PregnancyService._dated(data, -480)["pregnancy_progress"]["gestational_days"] == 0
        assert PregnancyService._dated(data, 330)["pregnancy_progress"]["gestational_days"] == 1


def test_actual_birth_freezes_the_history_without_replacing_estimate():
    history = PregnancyService._dated({"expected_due_date": "2024-12-05",
                                       "actual_delivery_date": "2024-12-07"}, 0)
    assert history["pregnancy_progress"]["gestational_days"] == 282
    assert history["expected_due_date"] == "2024-12-05"
