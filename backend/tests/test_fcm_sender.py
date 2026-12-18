from app.services import fcm_sender


def test_sender_is_owner_scoped_and_honors_preferences(monkeypatch):
    calls = []
    monkeypatch.setattr(fcm_sender.UserRepository, "get_user", lambda uid: {
        "notification_preferences": {"family": True},
    })
    monkeypatch.setattr(fcm_sender.DeviceTokenRepository, "list_for_user", lambda uid: [
        {"uid": uid, "token": "owned"},
        {"uid": "other", "token": "foreign"},
    ])
    monkeypatch.setattr(fcm_sender, "initialize_firebase", lambda: object())
    monkeypatch.setattr(fcm_sender.messaging, "send", lambda *args, **kwargs: calls.append(kwargs))

    result = fcm_sender.send_to_user(
        "mom", category="family", title="Family update", body="You have a new update.", dry_run=True
    )

    assert result == {"sent": 1, "skipped": 1, "disabled": 0}
    assert calls[0]["dry_run"] is True


def test_sender_does_not_send_when_category_disabled(monkeypatch):
    monkeypatch.setattr(fcm_sender.UserRepository, "get_user", lambda uid: {
        "notification_preferences": {"appointments": False},
    })
    monkeypatch.setattr(fcm_sender.DeviceTokenRepository, "list_for_user", lambda uid: [{"uid": uid, "token": "owned"}])
    result = fcm_sender.send_to_user(
        "mom", category="appointments", title="Appointment update", body="Your appointment was updated."
    )
    assert result == {"sent": 0, "skipped": 0, "disabled": 1}
