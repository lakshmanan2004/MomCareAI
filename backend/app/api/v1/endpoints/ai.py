from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from pydantic import BaseModel, ConfigDict, Field

from app.core.config import settings
from app.core.rate_limiter import RateLimiter, reset_rate_limit_backend_for_tests
from app.core.security import require_role
from app.repositories.ai_repository import AIRepository
from app.schemas.ai import (
    AIChatRequest,
    AIChatResponse,
    AIConversationDetail,
    AIConversationListResponse,
    AIConversationMetadata,
    AIConversationRenameRequest,
    AIDietReviewRequest,
    AIDietReviewResponse,
    AIDoctorQuestionsRequest,
    AIDoctorQuestionsResponse,
    AIExplainRecordRequest,
    AIExplainRecordResponse,
    AIWellnessCheckinRequest,
    AIWellnessCheckinResponse,
    AIVitalsTrendRequest,
    AIVitalsTrendResponse,
    AIPartnerBriefRequest,
    AIPartnerBriefResponse,
    AIPostpartumSummaryRequest,
    AIPostpartumSummaryResponse,
)
from app.services.ai_service import AIService
from app.services.health_record_service import HealthRecordService


router = APIRouter(
    prefix="/ai",
    tags=["AI Assistant"],
)

_ai_rate_limiter = RateLimiter()


def reset_rate_limiter() -> None:
    reset_rate_limit_backend_for_tests()


def _enforce_rate_limit(uid: str) -> None:
    _ai_rate_limiter.enforce(
        bucket="ai_chat",
        subject=uid,
        max_requests=settings.AI_RATE_LIMIT_MAX_REQUESTS,
        window_seconds=settings.AI_RATE_LIMIT_WINDOW_SECONDS,
        detail="Too many AI requests. Please wait a moment and try again.",
    )


@router.post(
    "/chat",
    response_model=AIChatResponse,
)
def chat_with_assistant(
    request: AIChatRequest,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    _enforce_rate_limit(current_user["uid"])
    _utc_offset = getattr(request, "utc_offset", None) or 0
    pregnancy_week, pregnancy_context = (
        AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"], utc_offset=_utc_offset
        )
        if _utc_offset
        else AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"]
        )
    )
    # Do not let a client-supplied week masquerade as verified profile data.
    trusted_request = request.model_copy(update={"pregnancy_week": pregnancy_week})
    return AIService.send_message(
        uid=current_user["uid"],
        portal_role=current_user["role"],
        request=trusted_request,
        pregnancy_context=pregnancy_context,
    )


class RecordSummaryPersistRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    conversation_id: str | None = None
    user_message: str = Field(min_length=1, max_length=2000)
    assistant_message: str = Field(min_length=1, max_length=8000)
    language: str = Field(default="en", pattern="^(en|ta)$")
    title: str | None = Field(default=None, max_length=120)


@router.post("/conversations/record-summary")
def persist_record_summary_to_chat(
    request: RecordSummaryPersistRequest,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    _enforce_rate_limit(current_user["uid"])
    uid = current_user["uid"]
    portal_role = current_user["role"]
    conv_id = (request.conversation_id or "").strip() or None

    if not conv_id:
        created = AIRepository.create_conversation(
            uid=uid,
            portal_role=portal_role,
            language=request.language,
            title=request.title or "Report Summary",
        )
        conv_id = created["conversation_id"]

    try:
        result = AIRepository.append_messages(
            conversation_id=conv_id,
            uid=uid,
            portal_role=portal_role,
            messages=[
                {
                    "role": "user",
                    "content": request.user_message.strip(),
                    "language": request.language,
                },
                {
                    "role": "assistant",
                    "content": request.assistant_message.strip(),
                    "language": request.language,
                },
            ],
            language=request.language,
        )
    except LookupError:
        created = AIRepository.create_conversation(
            uid=uid,
            portal_role=portal_role,
            language=request.language,
            title=request.title or "Report Summary",
        )
        result = AIRepository.append_messages(
            conversation_id=created["conversation_id"],
            uid=uid,
            portal_role=portal_role,
            messages=[
                {
                    "role": "user",
                    "content": request.user_message.strip(),
                    "language": request.language,
                },
                {
                    "role": "assistant",
                    "content": request.assistant_message.strip(),
                    "language": request.language,
                },
            ],
            language=request.language,
        )
    except PermissionError as exc:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=str(exc),
        ) from exc

    return {
        "success": True,
        "conversation": result["conversation"],
    }


_ALLOWED_CHAT_UPLOAD_TYPES = {
    "application/pdf",
    "image/jpeg",
    "image/png",
    "image/webp",
}
_MAX_CHAT_UPLOAD_BYTES = 10 * 1024 * 1024


@router.post("/analyze-upload")
async def analyze_chat_upload(
    file: UploadFile = File(...),
    language: str = Query("en"),
    prompt: str = Query(""),
    current_user: dict = Depends(require_role("mom", "dad")),
):
    _enforce_rate_limit(current_user["uid"])
    resolved_lang = "ta" if language == "ta" else "en"
    file_name = (file.filename or "report").strip()
    content_type = (file.content_type or "").lower().strip()
    if content_type == "image/jpg":
        content_type = "image/jpeg"
    if not content_type:
        lower = file_name.lower()
        if lower.endswith(".pdf"):
            content_type = "application/pdf"
        elif lower.endswith((".jpg", ".jpeg")):
            content_type = "image/jpeg"
        elif lower.endswith(".png"):
            content_type = "image/png"
        elif lower.endswith(".webp"):
            content_type = "image/webp"

    if content_type not in _ALLOWED_CHAT_UPLOAD_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only PDF, JPG, PNG, and WEBP files are supported.",
        )

    data = await file.read(_MAX_CHAT_UPLOAD_BYTES + 1)
    if not data:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The uploaded file is empty.",
        )
    if len(data) > _MAX_CHAT_UPLOAD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="File size exceeds the 10 MB limit.",
        )

    _, pregnancy_context = AIService.get_verified_pregnancy_context(
        current_user["uid"], current_user["role"]
    )
    analysis = AIService.analyze_health_record_document(
        record_title=file_name,
        category="lab_reports",
        record_date="",
        description=(prompt or "").strip()[:500],
        file_bytes=data,
        mime_type=content_type,
        language=resolved_lang,
        pregnancy_context=pregnancy_context,
    )
    return {
        "success": True,
        "analysis": analysis,
    }


@router.get(
    "/conversations",
    response_model=AIConversationListResponse,
)
def list_conversations(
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
def get_conversation_history(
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


@router.patch(
    "/conversations/{conversation_id}",
    response_model=AIConversationMetadata,
)
def rename_conversation(
    conversation_id: str,
    request: AIConversationRenameRequest,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    try:
        updated = AIRepository.rename_conversation(
            conversation_id=conversation_id,
            uid=current_user["uid"],
            portal_role=current_user["role"],
            title=request.title,
        )
    except PermissionError as exc:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=str(exc),
        )
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation not found.",
        )
    return updated


@router.delete(
    "/conversations/{conversation_id}",
)
def delete_conversation(
    conversation_id: str,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    try:
        deleted = AIRepository.delete_conversation(
            conversation_id=conversation_id,
            uid=current_user["uid"],
            portal_role=current_user["role"],
        )
    except PermissionError as exc:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=str(exc),
        )
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation not found.",
        )
    return {"success": True}


@router.post(
    "/diet-review",
    response_model=AIDietReviewResponse,
)
def generate_diet_review(
    request: AIDietReviewRequest,
    current_user: dict = Depends(require_role("mom")),
):
    _enforce_rate_limit(current_user["uid"])
    _utc_offset = getattr(request, "utc_offset", None) or 0
    pregnancy_week, pregnancy_context = (
        AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"], utc_offset=_utc_offset
        )
        if _utc_offset
        else AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"]
        )
    )
    enriched_context = {
        **(pregnancy_context or {}),
        **({"pregnancy_week": pregnancy_week} if pregnancy_week else {}),
    }
    return AIService.generate_diet_review(
        uid=current_user["uid"],
        request=request,
        pregnancy_context=enriched_context,
    )


@router.post(
    "/doctor-questions",
    response_model=AIDoctorQuestionsResponse,
)
def generate_doctor_questions(
    request: AIDoctorQuestionsRequest,
    current_user: dict = Depends(require_role("mom")),
):
    _enforce_rate_limit(current_user["uid"])
    _utc_offset = getattr(request, "utc_offset", None) or 0
    pregnancy_week, pregnancy_context = (
        AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"], utc_offset=_utc_offset
        )
        if _utc_offset
        else AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"]
        )
    )
    enriched_context = {
        **(pregnancy_context or {}),
        **({"pregnancy_week": pregnancy_week} if pregnancy_week else {}),
    }
    return AIService.generate_doctor_questions(
        uid=current_user["uid"],
        request=request,
        pregnancy_context=enriched_context,
    )


@router.post(
    "/explain-record",
    response_model=AIExplainRecordResponse,
)
def explain_health_record(
    request: AIExplainRecordRequest,
    current_user: dict = Depends(require_role("mom")),
):
    _enforce_rate_limit(current_user["uid"])
    record = HealthRecordService.get_record(request.record_id, current_user)
    attachment_bytes = None
    attachment_mime = None
    attachment = record.get("attachment")
    if isinstance(attachment, dict) and attachment.get("storage_path"):
        try:
            content, content_type, _ = HealthRecordService.download_attachment(
                request.record_id, current_user
            )
            attachment_bytes = content
            attachment_mime = content_type
        except HTTPException:
            # Fall back to explaining record metadata/notes if attachment cannot be loaded.
            attachment_bytes = None
            attachment_mime = None

    pregnancy_week, pregnancy_context = AIService.get_verified_pregnancy_context(
        current_user["uid"], current_user["role"]
    )
    enriched_context = {
        **(pregnancy_context or {}),
        **({"pregnancy_week": pregnancy_week} if pregnancy_week else {}),
    }
    return AIService.explain_health_record(
        record=record,
        language=request.language,
        pregnancy_context=enriched_context,
        attachment_bytes=attachment_bytes,
        attachment_mime=attachment_mime,
    )


@router.post(
    "/wellness-checkin",
    response_model=AIWellnessCheckinResponse,
)
def generate_wellness_checkin(
    request: AIWellnessCheckinRequest,
    current_user: dict = Depends(require_role("mom")),
):
    _enforce_rate_limit(current_user["uid"])
    _utc_offset = getattr(request, "utc_offset", None) or 0
    pregnancy_week, pregnancy_context = (
        AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"], utc_offset=_utc_offset
        )
        if _utc_offset
        else AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"]
        )
    )
    enriched_context = {
        **(pregnancy_context or {}),
        **({"pregnancy_week": pregnancy_week} if pregnancy_week else {}),
    }
    return AIService.generate_wellness_checkin(
        request=request,
        pregnancy_context=enriched_context,
    )


@router.post(
    "/vitals-trend",
    response_model=AIVitalsTrendResponse,
)
def generate_vitals_trend(
    request: AIVitalsTrendRequest,
    current_user: dict = Depends(require_role("mom")),
):
    _enforce_rate_limit(current_user["uid"])
    _utc_offset = getattr(request, "utc_offset", None) or 0
    pregnancy_week, pregnancy_context = (
        AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"], utc_offset=_utc_offset
        )
        if _utc_offset
        else AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"]
        )
    )
    enriched_context = {
        **(pregnancy_context or {}),
        **({"pregnancy_week": pregnancy_week} if pregnancy_week else {}),
    }
    return AIService.generate_vitals_trend(
        request=request,
        pregnancy_context=enriched_context,
    )


@router.post(
    "/partner-brief",
    response_model=AIPartnerBriefResponse,
)
def generate_partner_brief(
    request: AIPartnerBriefRequest,
    current_user: dict = Depends(require_role("dad")),
):
    _enforce_rate_limit(current_user["uid"])
    _utc_offset = getattr(request, "utc_offset", None) or 0
    pregnancy_week, pregnancy_context = (
        AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"], utc_offset=_utc_offset
        )
        if _utc_offset
        else AIService.get_verified_pregnancy_context(
            current_user["uid"], current_user["role"]
        )
    )
    enriched_context = {
        **(pregnancy_context or {}),
        **({"pregnancy_week": pregnancy_week} if pregnancy_week else {}),
    }
    return AIService.generate_partner_brief(
        language=request.language,
        pregnancy_context=enriched_context,
    )


@router.post(
    "/postpartum-summary",
    response_model=AIPostpartumSummaryResponse,
)
def generate_postpartum_summary(
    request: AIPostpartumSummaryRequest,
    current_user: dict = Depends(require_role("mom")),
):
    _enforce_rate_limit(current_user["uid"])
    return AIService.generate_postpartum_summary(request=request)
