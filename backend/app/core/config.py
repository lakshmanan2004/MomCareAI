
from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    APP_NAME: str = "MomCare AI"
    APP_ENV: str = "development"
    DEBUG: bool = False
    API_V1_PREFIX: str = "/api/v1"

    ALLOWED_ORIGINS: str = "http://localhost:3000,http://localhost:8080"

    GEMINI_API_KEY: str = ""
    GEMINI_MODEL: str = "gemini-3.5-flash-lite"
    AI_RATE_LIMIT_MAX_REQUESTS: int = 20
    AI_RATE_LIMIT_WINDOW_SECONDS: int = 60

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


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
