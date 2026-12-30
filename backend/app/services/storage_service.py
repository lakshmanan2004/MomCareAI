import re
from urllib.parse import quote

import httpx

from app.core.config import settings


class StorageConfigurationError(RuntimeError):
    pass


class StorageNotFoundError(FileNotFoundError):
    pass


class StorageTimeoutError(TimeoutError):
    pass


class StorageUpstreamError(RuntimeError):
    pass


_STORAGE_PATH_PATTERN = re.compile(
    r"^health_records/[A-Za-z0-9_-]{1,128}/[A-Za-z0-9_-]{1,128}/[A-Za-z0-9_.-]{1,128}$"
)


class StorageService:
    DEFAULT_TIMEOUT_SECONDS = 20.0

    @staticmethod
    def _get_config() -> tuple[str, str, str]:
        url = (settings.SUPABASE_URL or "").strip().rstrip("/")
        key = (settings.SUPABASE_SERVICE_ROLE_KEY or "").strip()
        bucket = (settings.SUPABASE_STORAGE_BUCKET or "").strip()

        if not url or not key or not bucket:
            raise StorageConfigurationError(
                "Supabase attachment storage is not configured."
            )
        is_prod = settings.APP_ENV.strip().lower() == "production"
        if is_prod and not url.startswith("https://"):
            raise StorageConfigurationError(
                "Supabase storage URL must use HTTPS in production."
            )
        if not (url.startswith("https://") or url.startswith("http://")):
            raise StorageConfigurationError(
                "Supabase storage URL configuration is invalid."
            )
        return url, key, bucket

    @staticmethod
    def avatar_path(uid: str) -> str:
        if not re.fullmatch(r"[A-Za-z0-9_-]{1,128}", uid):
            raise ValueError("Invalid account.")
        return f"profile_photos/{uid}/avatar.png"

    @staticmethod
    def validate_storage_path(storage_path: str) -> str:
        cleaned = (storage_path or "").strip()
        if (
            not cleaned
            or ".." in cleaned
            or cleaned.startswith("/")
            or not (_STORAGE_PATH_PATTERN.fullmatch(cleaned)
                    or re.fullmatch(r"memories/[A-Za-z0-9_-]{1,128}/[0-9a-f]{32}[.]png", cleaned)
                    or re.fullmatch(r"profile_photos/[A-Za-z0-9_-]{1,128}/avatar[.]png", cleaned))
        ):
            raise ValueError("Invalid storage path.")
        return cleaned

    @staticmethod
    def _build_object_url(base_url: str, bucket: str, storage_path: str) -> str:
        encoded_bucket = quote(bucket, safe="")
        encoded_path = quote(storage_path, safe="/")
        return f"{base_url}/storage/v1/object/{encoded_bucket}/{encoded_path}"

    @staticmethod
    def _auth_headers(service_key: str) -> dict[str, str]:
        return {
            "Authorization": f"Bearer {service_key}",
            "apikey": service_key,
        }

    @staticmethod
    def upload_attachment(
        storage_path: str,
        content: bytes,
        content_type: str,
    ) -> str:
        base_url, service_key, bucket = StorageService._get_config()
        validated_path = StorageService.validate_storage_path(storage_path)
        url = StorageService._build_object_url(base_url, bucket, validated_path)
        headers = {
            **StorageService._auth_headers(service_key),
            "Content-Type": content_type,
            "x-upsert": "true" if validated_path.startswith("profile_photos/") else "false",
        }

        try:
            with httpx.Client(timeout=StorageService.DEFAULT_TIMEOUT_SECONDS) as client:
                response = client.post(url, headers=headers, content=content)
        except httpx.TimeoutException as exc:
            raise StorageTimeoutError("Storage upload timed out.") from exc
        except httpx.HTTPError as exc:
            raise StorageUpstreamError("Storage upload failed.") from exc

        if response.status_code not in (200, 201):
            raise StorageUpstreamError(
                f"Storage upload failed with status {response.status_code}."
            )
        return validated_path

    @staticmethod
    def download_attachment(storage_path: str) -> bytes:
        base_url, service_key, bucket = StorageService._get_config()
        validated_path = StorageService.validate_storage_path(storage_path)
        url = StorageService._build_object_url(base_url, bucket, validated_path)
        headers = StorageService._auth_headers(service_key)

        try:
            with httpx.Client(timeout=StorageService.DEFAULT_TIMEOUT_SECONDS) as client:
                response = client.get(url, headers=headers)
        except httpx.TimeoutException as exc:
            raise StorageTimeoutError("Storage download timed out.") from exc
        except httpx.HTTPError as exc:
            raise StorageUpstreamError("Storage download failed.") from exc

        if response.status_code == 404:
            raise StorageNotFoundError("Attachment file not found in storage.")
        if response.status_code != 200:
            raise StorageUpstreamError(
                f"Storage download failed with status {response.status_code}."
            )
        return response.content

    @staticmethod
    def delete_attachment(storage_path: str) -> None:
        base_url, service_key, bucket = StorageService._get_config()
        validated_path = StorageService.validate_storage_path(storage_path)
        url = StorageService._build_object_url(base_url, bucket, validated_path)
        headers = StorageService._auth_headers(service_key)

        try:
            with httpx.Client(timeout=StorageService.DEFAULT_TIMEOUT_SECONDS) as client:
                response = client.delete(url, headers=headers)
        except httpx.TimeoutException as exc:
            raise StorageTimeoutError("Storage deletion timed out.") from exc
        except httpx.HTTPError as exc:
            raise StorageUpstreamError("Storage deletion failed.") from exc

        if response.status_code in (200, 204, 404):
            return
        raise StorageUpstreamError(
            f"Storage deletion failed with status {response.status_code}."
        )
