from datetime import date

from fastapi import APIRouter, Depends, File, Query, Response, UploadFile, status

from app.core.security import require_role
from app.schemas.health_records import (
    HealthRecordAnalyzeRequest,
    HealthRecordCategory,
    HealthRecordCreate,
    HealthRecordListResponse,
    HealthRecordUpdate,
)
from app.services.health_record_service import HealthRecordService


router = APIRouter(
    prefix="/health-records",
    tags=["Health Records"],
)


@router.post(
    "",
    status_code=status.HTTP_201_CREATED,
)
async def create_health_record(
    request: HealthRecordCreate,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Health record created successfully.",
        "record": HealthRecordService.create_record(current_user, request),
    }


@router.get(
    "",
    response_model=HealthRecordListResponse,
)
async def list_health_records(
    category: HealthRecordCategory | None = Query(default=None),
    start_date: date | None = Query(default=None),
    end_date: date | None = Query(default=None),
    limit: int = Query(default=20, ge=1, le=100),
    cursor: str | None = Query(default=None),
    current_user: dict = Depends(require_role("mom", "dad")),
):
    result = HealthRecordService.list_records(
        current_user=current_user,
        category=category,
        start_date=start_date,
        end_date=end_date,
        limit=limit,
        cursor=cursor,
    )
    return {
        "success": True,
        **result,
    }


@router.get("/{record_id}")
async def get_health_record(
    record_id: str,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    record = HealthRecordService.get_readable_record(record_id, current_user)
    if current_user.get("role") == "dad":
        record = {**record, "owner_uid": None, "family_id": None}
    return {
        "success": True,
        "record": record,
    }


@router.patch("/{record_id}")
async def update_health_record(
    record_id: str,
    request: HealthRecordUpdate,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Health record updated successfully.",
        "record": HealthRecordService.update_record(
            record_id,
            current_user,
            request,
        ),
    }


@router.delete("/{record_id}")
async def delete_health_record(
    record_id: str,
    current_user: dict = Depends(require_role("mom")),
):
    return {
        "success": True,
        "message": "Health record deleted successfully.",
        "record": HealthRecordService.delete_record(record_id, current_user),
    }


@router.post("/{record_id}/attachment")
async def upload_health_record_attachment(
    record_id: str,
    file: UploadFile = File(...),
    current_user: dict = Depends(require_role("mom")),
):
    record = await HealthRecordService.upload_attachment(
        record_id,
        current_user,
        file,
    )
    return {
        "success": True,
        "message": "Attachment uploaded successfully.",
        "record": record,
    }


@router.get("/{record_id}/attachment")
async def download_health_record_attachment(
    record_id: str,
    current_user: dict = Depends(require_role("mom", "dad")),
):
    content, content_type, safe_name = HealthRecordService.download_attachment(
        record_id,
        current_user,
    )
    return Response(
        content=content,
        media_type=content_type,
        headers={
            "Content-Disposition": f'attachment; filename="{safe_name}"',
            "Cache-Control": "no-store",
            "X-Content-Type-Options": "nosniff",
        },
    )


@router.delete("/{record_id}/attachment")
async def delete_health_record_attachment(
    record_id: str,
    current_user: dict = Depends(require_role("mom")),
):
    record = HealthRecordService.remove_attachment(record_id, current_user)
    return {
        "success": True,
        "message": "Attachment deleted successfully.",
        "record": record,
    }


@router.post("/{record_id}/analyze")
async def analyze_health_record(
    record_id: str,
    request: HealthRecordAnalyzeRequest | None = None,
    current_user: dict = Depends(require_role("mom")),
):
    payload = request or HealthRecordAnalyzeRequest()
    result = HealthRecordService.analyze_record(
        record_id=record_id,
        current_user=current_user,
        language=payload.language,
        force=payload.force,
    )
    return {
        "success": True,
        **result,
    }
