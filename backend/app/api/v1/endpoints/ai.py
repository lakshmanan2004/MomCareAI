from collections import defaultdict, deque
from threading import Lock
import time

from fastapi import APIRouter, Depends, HTTPException, Query, status

from app.core.config import settings
from app.core.security import require_role
from app.repositories.ai_repository import AIRepository
from app.schemas.ai import (
    AIChatRequest,
    AIChatResponse,
    AIConversationDetail,
    AIConversationListResponse,
)
from app.services.ai_service import AIService


router = APIRouter(
    prefix="/ai",
    tags=["AI Assistant"],
)

_rate_limit_lock = Lock()
_user_request_timestamps: dict[str, deque[float]] = defaultdict(deque)


def reset_rate_limiter() -> None:
    with _rate_limit_lock:
        _user_request_timestamps.clear()


def _enforce_rate_limit(uid: str) -> None:
    max_requests = max(1, settings.AI_RATE_LIMIT_MAX_REQUESTS)
    window_seconds = max(1, settings.AI_RATE_LIMIT_WINDOW_SECONDS)
    now = time.monotonic()
    cutoff = now - window_seconds

    with _rate_limit_lock:
        timestamps = _user_request_timestamps[uid]
        while timestamps and timestamps[0] <= cutoff:
            timestamps.popleft()
        if len(timestamps) >= max_requests:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many AI requests. Please wait a moment and try again.",
            )
        timestamps.append(now)


@router.post(
    "/chat",
    response_model=AIChatResponse,
)
async def chat_with_assistant(
    request: AIChatRequest,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    _enforce_rate_limit(current_user["uid"])
    pregnancy_week, pregnancy_context = AIService.get_verified_pregnancy_context(
        current_user["uid"], current_user["role"]
    )
    # Do not let a client-supplied week masquerade as verified profile data.
    trusted_request = request.model_copy(update={"pregnancy_week": pregnancy_week})
    return AIService.send_message(
        uid=current_user["uid"],
        portal_role=current_user["role"],
        request=trusted_request,
        pregnancy_context=pregnancy_context,
    )


@router.get(
    "/conversations",
    response_model=AIConversationListResponse,
)
async def list_conversations(
    limit: int = Query(default=20, ge=1, le=50),
    cursor: str | None = Query(default=None),
    current_user: dict = Depends(require_role("mom", "dad")),
):
    result = AIRepository.list_conversations(
        uid=current_user["uid"],
        portal_role=current_user["role"],
        limit=limit,
        cursor=cursor,
    )
    return {
        "success": True,
        **result,
    }


@router.get(
    "/conversations/{conversation_id}",
    response_model=AIConversationDetail,
)
async def get_conversation_history(
    conversation_id: str,
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    current_user: dict = Depends(require_role("mom", "dad")),
):
    try:
        conversation = AIRepository.get_conversation(
            conversation_id=conversation_id,
            uid=current_user["uid"],
            portal_role=current_user["role"],
            message_limit=limit,
            message_offset=offset,
        )
    except PermissionError as exc:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=str(exc),
        )

    if conversation is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation not found.",
        )

    return conversation
