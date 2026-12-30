
from functools import lru_cache
import logging

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

logger = logging.getLogger(__name__)

_TRUTHY_BOOL_VALUES = {"1", "true", "yes", "on"}
_FALSY_BOOL_VALUES = {"0", "false", "no", "off", ""}


class Settings(BaseSettings):
    APP_NAME: str = "MomCare AI"
    APP_ENV: str = "development"
    DEBUG: bool = False
    API_V1_PREFIX: str = "/api/v1"

    @field_validator("DEBUG", mode="before")
    @classmethod
    def _parse_debug_safely(cls, value: object) -> bool:
        """DEF-008: Coerce unrelated host env values (e.g. DEBUG=WARN) safely to False."""
        if isinstance(value, bool):
            return value
        if isinstance(value, int):
            return value == 1
        if isinstance(value, str):
            normalized = value.strip().lower()
            if normalized in _TRUTHY_BOOL_VALUES:
                return True
            if normalized in _FALSY_BOOL_VALUES:
                return False
            logger.warning(
                "Unrecognized DEBUG environment value; defaulting DEBUG to False."
            )
            return False
        logger.warning("Invalid DEBUG environment value type; defaulting DEBUG to False.")
        return False

    ALLOWED_ORIGINS: str = "http://localhost:3000,http://localhost:8080"

    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-3.5-flash-lite"
    AI_RATE_LIMIT_MAX_REQUESTS: int = 20
    AI_RATE_LIMIT_WINDOW_SECONDS: int = 60

    INVITE_CODE_SECRET: str = ""
    INVITE_CLAIM_RATE_LIMIT_MAX_REQUESTS: int = 10
    INVITE_CLAIM_RATE_LIMIT_WINDOW_SECONDS: int = 300

    TRUST_PROXY_HEADERS: bool = False
    TRUSTED_PROXY_COUNT: int = 0

    FIREBASE_PROJECT_ID: str = ""
    FIREBASE_CREDENTIALS_PATH: str = ""
    FIREBASE_ACTION_CODE_URL: str = ""

    SMTP_HOST: str = ""
    SMTP_PORT: int = 587
    SMTP_USER: str = ""
    SMTP_PASSWORD: str = ""
    SMTP_FROM_EMAIL: str = ""
    SMTP_USE_TLS: bool = True

    BREVO_API_KEY: str = ""
    BREVO_SENDER_EMAIL: str = ""
    BREVO_SENDER_NAME: str = "MomCare AI"

    AUTO_DELETE_ORPHANED_FAMILY_DATA: bool = False
    SHARED_DATA_RETENTION_DAYS: int = 90

    SUPABASE_URL: str = ""
    SUPABASE_SERVICE_ROLE_KEY: str = ""
    SUPABASE_STORAGE_BUCKET: str = "health-records"

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )

    @property
    def cors_origins(self) -> list[str]:
        return [
            origin.strip()
            for origin in self.ALLOWED_ORIGINS.split(",")
            if origin.strip()
        ]

    def validate_production_settings(self) -> None:
        if self.APP_ENV.strip().lower() != "production":
            return
        if self.DEBUG:
            raise RuntimeError("DEBUG must be false when APP_ENV=production.")
        origins = self.cors_origins
        if not origins or any(
            origin == "*" or "localhost" in origin or "127.0.0.1" in origin
            for origin in origins
        ):
            raise RuntimeError(
                "ALLOWED_ORIGINS must specify explicit non-localhost production origins."
            )
        if not self.FIREBASE_PROJECT_ID.strip():
            raise RuntimeError("FIREBASE_PROJECT_ID must be configured in production.")
        if len(self.INVITE_CODE_SECRET.strip()) < 32:
            raise RuntimeError(
                "INVITE_CODE_SECRET must be at least 32 characters in production."
            )


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
