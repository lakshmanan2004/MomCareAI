from datetime import datetime, timezone
import uuid

from google.cloud.firestore_v1.base_query import FieldFilter

from app.services.firebase import get_firestore_client


class AIRepository:

    COLLECTION = "ai_conversations"
    VALID_PORTAL_ROLES = {"mom", "dad"}
    VALID_LANGUAGES = {"en", "ta"}
    DEFAULT_CONVERSATION_LIMIT = 20
    MAX_CONVERSATION_LIMIT = 50
    DEFAULT_MESSAGE_LIMIT = 50
    MAX_MESSAGE_LIMIT = 100
    MAX_MESSAGES_PER_CONVERSATION = 200

    @staticmethod
    def delete_conversations_for_user(uid: str) -> int:
        """Delete only conversations owned by the account being removed."""
        db = get_firestore_client()
        query = db.collection(AIRepository.COLLECTION).where("uid", "==", uid)
        batch = db.batch()
        count = 0
        for snapshot in query.stream():
            batch.delete(snapshot.reference)
            count += 1
            if count % 400 == 0:
                batch.commit()
                batch = db.batch()
        if count % 400:
            batch.commit()
        return count

    @staticmethod
    def _validate_owner_and_role(uid: str, portal_role: str) -> None:
        if not uid or not uid.strip():
            raise ValueError("Authenticated user UID is required.")
        if portal_role not in AIRepository.VALID_PORTAL_ROLES:
            raise ValueError("Invalid portal role.")

    @staticmethod
    def _validate_language(language: str) -> str:
        if language not in AIRepository.VALID_LANGUAGES:
            raise ValueError("Unsupported language.")
        return language

    @staticmethod
    def _to_metadata(doc_id: str, data: dict) -> dict:
        return {
            "conversation_id": doc_id,
            "uid": data["uid"],
            "portal_role": data["portal_role"],
            "language": data.get("language", "en"),
            "title": data.get("title", "New Conversation"),
            "last_message_preview": data.get("last_message_preview", ""),
            "message_count": data.get("message_count", len(data.get("messages", []))),
            "created_at": data["created_at"],
            "updated_at": data["updated_at"],
        }

    @staticmethod
    def create_conversation(
        uid: str,
        portal_role: str,
        language: str = "en",
        title: str | None = None,
        conversation_id: str | None = None,
    ) -> dict:
        AIRepository._validate_owner_and_role(uid, portal_role)
        normalized_lang = AIRepository._validate_language(language)

        db = get_firestore_client()
        now = datetime.now(timezone.utc)
        doc_id = (conversation_id or "").strip() or str(uuid.uuid4())
        resolved_title = (title or "").strip() or (
            "MomCare AI Chat" if portal_role == "mom" else "DadCare AI Chat"
        )

        conversation_data = {
            "conversation_id": doc_id,
            "uid": uid,
            "portal_role": portal_role,
            "language": normalized_lang,
            "title": resolved_title[:120],
            "last_message_preview": "",
            "message_count": 0,
            "messages": [],
            "created_at": now,
            "updated_at": now,
        }

        db.collection(AIRepository.COLLECTION).document(doc_id).set(conversation_data)
        return conversation_data

    @staticmethod
    def get_conversation(
        conversation_id: str,
        uid: str,
        portal_role: str | None = None,
        message_limit: int = DEFAULT_MESSAGE_LIMIT,
        message_offset: int = 0,
    ) -> dict | None:
        if not uid or not uid.strip():
            raise ValueError("Authenticated user UID is required.")
        if portal_role is not None and portal_role not in AIRepository.VALID_PORTAL_ROLES:
            raise ValueError("Invalid portal role.")

        db = get_firestore_client()
        snapshot = (
            db.collection(AIRepository.COLLECTION)
            .document(conversation_id)
            .get()
        )

        if not snapshot.exists:
            return None

        data = snapshot.to_dict()
        if data.get("uid") != uid:
            raise PermissionError("You do not have access to this conversation.")
        if portal_role is not None and data.get("portal_role") != portal_role:
            raise PermissionError("Conversation belongs to a different portal.")

        all_messages = list(data.get("messages", []))
        total_messages = len(all_messages)
        clamped_limit = max(1, min(message_limit, AIRepository.MAX_MESSAGE_LIMIT))
        clamped_offset = max(0, message_offset)

        # Slice chronologically from the newest window backward by offset.
        end_index = max(0, total_messages - clamped_offset)
        start_index = max(0, end_index - clamped_limit)
        paged_messages = all_messages[start_index:end_index]

        return {
            "conversation": AIRepository._to_metadata(snapshot.id, data),
            "messages": paged_messages,
            "total_messages": total_messages,
            "has_more": start_index > 0,
        }

    @staticmethod
    def append_messages(
        conversation_id: str,
        uid: str,
        portal_role: str,
        messages: list[dict],
        language: str | None = None,
        title: str | None = None,
    ) -> dict:
        AIRepository._validate_owner_and_role(uid, portal_role)
        if not messages:
            raise ValueError("At least one message is required.")

        db = get_firestore_client()
        doc_ref = db.collection(AIRepository.COLLECTION).document(conversation_id)
        snapshot = doc_ref.get()

        if not snapshot.exists:
            raise LookupError("Conversation not found.")

        existing = snapshot.to_dict()
        if existing.get("uid") != uid:
            raise PermissionError("You do not have access to this conversation.")
        if existing.get("portal_role") != portal_role:
            raise PermissionError("Conversation belongs to a different portal.")

        now = datetime.now(timezone.utc)
        sanitized_new_messages = []
        for msg in messages:
            msg_role = msg.get("role")
            if msg_role not in ("user", "assistant"):
                raise ValueError("Invalid message role.")
            content = str(msg.get("content", "")).strip()
            if not content:
                raise ValueError("Message content cannot be empty.")
            msg_lang = AIRepository._validate_language(
                msg.get("language") or existing.get("language", "en")
            )
            sanitized_new_messages.append(
                {
                    "message_id": str(msg.get("message_id") or uuid.uuid4()),
                    "role": msg_role,
                    "content": content,
                    "language": msg_lang,
                    "timestamp": msg.get("timestamp") or now,
                }
            )

        combined = list(existing.get("messages", [])) + sanitized_new_messages
        if len(combined) > AIRepository.MAX_MESSAGES_PER_CONVERSATION:
            combined = combined[-AIRepository.MAX_MESSAGES_PER_CONVERSATION :]

        last_content = sanitized_new_messages[-1]["content"]
        preview = last_content[:120]

        update_payload = {
            "messages": combined,
            "message_count": len(combined),
            "last_message_preview": preview,
            "updated_at": now,
        }
        if language is not None:
            update_payload["language"] = AIRepository._validate_language(language)
        if title is not None and title.strip():
            update_payload["title"] = title.strip()[:120]

        doc_ref.update(update_payload)
        updated = {**existing, **update_payload}
        return {
            "conversation": AIRepository._to_metadata(snapshot.id, updated),
            "appended_messages": sanitized_new_messages,
        }

    @staticmethod
    def list_conversations(
        uid: str,
        portal_role: str,
        limit: int = DEFAULT_CONVERSATION_LIMIT,
        cursor: str | None = None,
    ) -> dict:
        AIRepository._validate_owner_and_role(uid, portal_role)

        db = get_firestore_client()
        clamped_limit = max(1, min(limit, AIRepository.MAX_CONVERSATION_LIMIT))

        snapshots = (
            db.collection(AIRepository.COLLECTION)
            .where(filter=FieldFilter("uid", "==", uid))
            .where(filter=FieldFilter("portal_role", "==", portal_role))
            .stream()
        )

        items = [
            AIRepository._to_metadata(snap.id, snap.to_dict())
            for snap in snapshots
        ]
        items.sort(key=lambda item: item["updated_at"], reverse=True)

        start_idx = 0
        if cursor:
            for idx, item in enumerate(items):
                if item["conversation_id"] == cursor:
                    start_idx = idx + 1
                    break

        page = items[start_idx : start_idx + clamped_limit]
        has_more = (start_idx + clamped_limit) < len(items)
        next_cursor = page[-1]["conversation_id"] if has_more and page else None

        return {
            "conversations": page,
            "next_cursor": next_cursor,
            "has_more": has_more,
        }

    @staticmethod
    def rename_conversation(
        conversation_id: str,
        uid: str,
        portal_role: str,
        title: str,
    ) -> dict | None:
        db = get_firestore_client()
        doc_ref = db.collection(AIRepository.COLLECTION).document(conversation_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return None
        data = snapshot.to_dict() or {}
        if data.get("uid") != uid or data.get("portal_role") != portal_role:
            raise PermissionError("You do not have access to this conversation.")
        cleaned_title = title.strip()[:120]
        now = datetime.now(timezone.utc)
        doc_ref.update({"title": cleaned_title, "updated_at": now})
        merged = {**data, "title": cleaned_title, "updated_at": now}
        return AIRepository._to_metadata(conversation_id, merged)

    @staticmethod
    def delete_conversation(
        conversation_id: str,
        uid: str,
        portal_role: str,
    ) -> bool:
        db = get_firestore_client()
        doc_ref = db.collection(AIRepository.COLLECTION).document(conversation_id)
        snapshot = doc_ref.get()
        if not snapshot.exists:
            return False
        data = snapshot.to_dict() or {}
        if data.get("uid") != uid or data.get("portal_role") != portal_role:
            raise PermissionError("You do not have access to this conversation.")
        doc_ref.delete()
        return True
