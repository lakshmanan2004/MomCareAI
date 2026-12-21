from datetime import datetime, timezone
from pydantic import ValidationError
import pytest

from app.repositories.ai_repository import AIRepository
from app.schemas.ai import (
    AIChatMessage,
    AIChatRequest,
    AIChatResponse,
    AIConversationMetadata,
)


class _FakeSnapshot:
    def __init__(self, doc_id: str, data: dict | None):
        self.id = doc_id
        self._data = dict(data) if data is not None else None
        self.exists = data is not None

    def to_dict(self):
        return dict(self._data) if self._data is not None else None


class _FakeDocumentRef:
    def __init__(self, store: dict, doc_id: str):
        self._store = store
        self._doc_id = doc_id

    def set(self, data: dict):
        self._store[self._doc_id] = dict(data)

    def get(self):
        return _FakeSnapshot(self._doc_id, self._store.get(self._doc_id))

    def update(self, data: dict):
        if self._doc_id not in self._store:
            raise KeyError("Missing document")
        self._store[self._doc_id] = {**self._store[self._doc_id], **data}

    def delete(self):
        self._store.pop(self._doc_id, None)


class _FakeQuery:
    def __init__(self, store: dict, filters: list[tuple[str, str, object]] | None = None):
        self._store = store
        self._filters = list(filters or [])

    def where(self, field: str | None = None, op: str | None = None, value: object = None, *, filter=None):
        if filter is not None:
            return _FakeQuery(
                self._store,
                [*self._filters, (filter.field_path, filter.op_string, filter.value)],
            )
        return _FakeQuery(self._store, [*self._filters, (field, op, value)])

    def stream(self):
        results = []
        for doc_id, data in self._store.items():
            matched = True
            for field, op, value in self._filters:
                if op == "==" and data.get(field) != value:
                    matched = False
                    break
            if matched:
                results.append(_FakeSnapshot(doc_id, data))
        return results


class _FakeCollection:
    def __init__(self, store: dict):
        self._store = store

    def document(self, doc_id: str):
        return _FakeDocumentRef(self._store, doc_id)

    def where(self, field: str | None = None, op: str | None = None, value: object = None, *, filter=None):
        return _FakeQuery(self._store).where(field, op, value, filter=filter)


class _FakeFirestoreClient:
    def __init__(self):
        self.collections: dict[str, dict[str, dict]] = {}

    def collection(self, name: str):
        store = self.collections.setdefault(name, {})
        return _FakeCollection(store)


@pytest.fixture
def fake_db(monkeypatch):
    db = _FakeFirestoreClient()
    monkeypatch.setattr("app.repositories.ai_repository.get_firestore_client", lambda: db)
    return db


def test_ai_schemas_validate_and_reject_invalid_inputs():
    req = AIChatRequest(
        conversation_id="   ",
        message="  How much water should I drink?  ",
        language="ta",
        pregnancy_week=24,
    )
    assert req.conversation_id is None
    assert req.message == "How much water should I drink?"
    assert req.language == "ta"
    assert req.pregnancy_week == 24

    with pytest.raises(ValidationError):
        AIChatRequest(message="   ")

    with pytest.raises(ValidationError):
        AIChatRequest(message="Hello", language="fr")

    with pytest.raises(ValidationError):
        AIChatRequest(message="Hello", pregnancy_week=50)

    # Extra fields such as uid or portal_role must be rejected
    with pytest.raises(ValidationError):
        AIChatRequest(message="Hello", uid="spoofed-uid")

    with pytest.raises(ValidationError):
        AIChatRequest(message="Hello", portal_role="dad")

    now = datetime.now(timezone.utc)
    msg = AIChatMessage(role="user", content="Hi", language="en", timestamp=now)
    meta = AIConversationMetadata(
        conversation_id="conv-1",
        uid="mom-1",
        portal_role="mom",
        language="en",
        title="MomCare AI Chat",
        created_at=now,
        updated_at=now,
    )
    reply = AIChatMessage(role="assistant", content="Hello!", language="en", timestamp=now)
    resp = AIChatResponse(conversation=meta, user_message=msg, assistant_message=reply)
    assert resp.success is True


def test_create_conversation_and_append_messages(fake_db):
    created = AIRepository.create_conversation(
        uid="mom-1",
        portal_role="mom",
        language="ta",
        title="Second Trimester",
        conversation_id="conv-1",
    )

    assert created["conversation_id"] == "conv-1"
    assert created["uid"] == "mom-1"
    assert created["portal_role"] == "mom"
    assert created["language"] == "ta"
    assert "ai_conversations" in fake_db.collections

    updated = AIRepository.append_messages(
        conversation_id="conv-1",
        uid="mom-1",
        portal_role="mom",
        messages=[
            {"role": "user", "content": "What foods help with iron?", "language": "en"},
            {"role": "assistant", "content": "Spinach and lentils are good sources.", "language": "en"},
        ],
    )

    assert updated["conversation"]["message_count"] == 2
    assert updated["conversation"]["last_message_preview"].startswith("Spinach")

    loaded = AIRepository.get_conversation(
        conversation_id="conv-1",
        uid="mom-1",
        portal_role="mom",
    )
    assert loaded is not None
    assert loaded["total_messages"] == 2
    assert len(loaded["messages"]) == 2
    assert loaded["messages"][0]["role"] == "user"
    assert loaded["messages"][1]["role"] == "assistant"


def test_user_ownership_isolation(fake_db):
    AIRepository.create_conversation(
        uid="mom-1",
        portal_role="mom",
        conversation_id="conv-mom-1",
    )

    with pytest.raises(PermissionError):
        AIRepository.get_conversation(conversation_id="conv-mom-1", uid="mom-2")

    with pytest.raises(PermissionError):
        AIRepository.append_messages(
            conversation_id="conv-mom-1",
            uid="mom-2",
            portal_role="mom",
            messages=[{"role": "user", "content": "Unauthorized"}],
        )

    other_list = AIRepository.list_conversations(uid="mom-2", portal_role="mom")
    assert other_list["conversations"] == []


def test_mom_and_dad_conversation_separation(fake_db):
    AIRepository.create_conversation(
        uid="user-1",
        portal_role="mom",
        conversation_id="conv-mom",
    )
    AIRepository.create_conversation(
        uid="user-1",
        portal_role="dad",
        conversation_id="conv-dad",
    )

    with pytest.raises(PermissionError):
        AIRepository.get_conversation(
            conversation_id="conv-mom",
            uid="user-1",
            portal_role="dad",
        )

    with pytest.raises(PermissionError):
        AIRepository.append_messages(
            conversation_id="conv-dad",
            uid="user-1",
            portal_role="mom",
            messages=[{"role": "user", "content": "Cross-portal"}],
        )

    mom_convs = AIRepository.list_conversations(uid="user-1", portal_role="mom")
    dad_convs = AIRepository.list_conversations(uid="user-1", portal_role="dad")
    assert [c["conversation_id"] for c in mom_convs["conversations"]] == ["conv-mom"]
    assert [c["conversation_id"] for c in dad_convs["conversations"]] == ["conv-dad"]


def test_missing_conversation_handling(fake_db):
    assert AIRepository.get_conversation(conversation_id="does-not-exist", uid="mom-1") is None

    with pytest.raises(LookupError):
        AIRepository.append_messages(
            conversation_id="does-not-exist",
            uid="mom-1",
            portal_role="mom",
            messages=[{"role": "user", "content": "Hello"}],
        )


def test_pagination_and_message_limits(fake_db, monkeypatch):
    monkeypatch.setattr(AIRepository, "MAX_MESSAGES_PER_CONVERSATION", 5)

    AIRepository.create_conversation(
        uid="mom-1",
        portal_role="mom",
        conversation_id="conv-paged",
    )

    # Append 7 messages -> repository bounds stored messages to 5 newest
    for i in range(1, 8):
        AIRepository.append_messages(
            conversation_id="conv-paged",
            uid="mom-1",
            portal_role="mom",
            messages=[{"role": "user", "content": f"Message {i}"}],
        )

    page1 = AIRepository.get_conversation(
        conversation_id="conv-paged",
        uid="mom-1",
        portal_role="mom",
        message_limit=2,
        message_offset=0,
    )
    assert page1["total_messages"] == 5
    assert [m["content"] for m in page1["messages"]] == ["Message 6", "Message 7"]
    assert page1["has_more"] is True

    page2 = AIRepository.get_conversation(
        conversation_id="conv-paged",
        uid="mom-1",
        portal_role="mom",
        message_limit=3,
        message_offset=2,
    )
    assert [m["content"] for m in page2["messages"]] == ["Message 3", "Message 4", "Message 5"]
    assert page2["has_more"] is False

    # Conversation list cursor pagination
    for idx in range(1, 5):
        AIRepository.create_conversation(
            uid="dad-1",
            portal_role="dad",
            conversation_id=f"dad-conv-{idx}",
        )

    first_list = AIRepository.list_conversations(uid="dad-1", portal_role="dad", limit=2)
    assert len(first_list["conversations"]) == 2
    assert first_list["has_more"] is True
    assert first_list["next_cursor"] is not None

    second_list = AIRepository.list_conversations(
        uid="dad-1",
        portal_role="dad",
        limit=2,
        cursor=first_list["next_cursor"],
    )
    assert len(second_list["conversations"]) == 2
    assert second_list["has_more"] is False
    assert second_list["next_cursor"] is None
