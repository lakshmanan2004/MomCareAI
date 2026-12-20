
from contextlib import asynccontextmanager
import logging

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.core.config import settings
from app.services.firebase import initialize_firebase

logger = logging.getLogger(__name__)
from app.api.v1.endpoints.care import router as care_router
from app.api.v1.endpoints.family_activity import router as activity_router
from app.api.v1.endpoints.appointments import router as appointments_router
from app.api.v1.endpoints.reminders import router as reminders_router
from app.api.v1.endpoints.ai import router as ai_router
from app.api.v1.endpoints.auth import router as auth_router
from app.api.v1.endpoints.users import router as users_router
from app.api.v1.endpoints.families import router as families_router

from app.api.v1.endpoints.sharing import router as sharing_router
from app.api.v1.endpoints.pregnancy import router as pregnancy_router
from app.api.v1.endpoints.health_records import router as health_records_router
from app.api.v1.endpoints.vitals import router as vitals_router
from app.api.v1.endpoints.device_tokens import router as device_tokens_router

@asynccontextmanager
async def lifespan(app: FastAPI):
    settings.validate_production_settings()
    initialize_firebase()
    yield


app = FastAPI(
    title=settings.APP_NAME,
    description="AI-powered Pregnancy Care and Maternal Wellness API",
    version="1.0.0",
    debug=settings.DEBUG,
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origins,
    allow_credentials=False,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)


@app.middleware("http")
async def add_security_headers(request: Request, call_next):
    response = await call_next(request)
    response.headers.setdefault("X-Content-Type-Options", "nosniff")
    response.headers.setdefault("X-Frame-Options", "DENY")
    response.headers.setdefault("Referrer-Policy", "no-referrer")
    if settings.APP_ENV.strip().lower() == "production":
        response.headers.setdefault(
            "Strict-Transport-Security", "max-age=31536000; includeSubDomains"
        )
    return response


@app.exception_handler(Exception)
async def unhandled_exception_handler(request: Request, exc: Exception):
    logger.exception("Unhandled error on %s %s", request.method, request.url.path)
    return JSONResponse(
        status_code=500,
        content={"success": False, "detail": "Internal server error."},
    )

app.include_router(care_router, prefix=settings.API_V1_PREFIX)
app.include_router(activity_router, prefix=settings.API_V1_PREFIX)
app.include_router(appointments_router, prefix=settings.API_V1_PREFIX)
app.include_router(reminders_router, prefix=settings.API_V1_PREFIX)
app.include_router(
    auth_router,
    prefix=settings.API_V1_PREFIX,
)

app.include_router(
    users_router,
    prefix=settings.API_V1_PREFIX,
)

app.include_router(
    families_router,
    prefix=settings.API_V1_PREFIX,
)

app.include_router(
    sharing_router,
    prefix=settings.API_V1_PREFIX,
)

app.include_router(
    pregnancy_router, 
    prefix=settings.API_V1_PREFIX
)

app.include_router(
    ai_router,
    prefix=settings.API_V1_PREFIX,
)

app.include_router(
    health_records_router,
    prefix=settings.API_V1_PREFIX,
)

app.include_router(
    vitals_router,
    prefix=settings.API_V1_PREFIX,
)
app.include_router(device_tokens_router, prefix=settings.API_V1_PREFIX)

@app.get("/")
async def root():
    return {
        "success": True,
        "message": "Welcome to MomCare AI API",
        "version": "1.0.0",
    }


@app.get("/health")
async def health_check():
    return {
        "success": True,
        "status": "healthy",
        "service": settings.APP_NAME,
    }


@app.get("/health/ready")
def readiness_check():
    try:
        from app.services.firebase import get_firestore_client

        get_firestore_client()
        return {
            "success": True,
            "status": "ready",
            "service": settings.APP_NAME,
        }
    except Exception:
        logger.warning("Readiness check failed: Firestore unavailable.")
        return JSONResponse(
            status_code=503,
            content={"success": False, "status": "unavailable"},
        )
