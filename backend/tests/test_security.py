
import pytest
from unittest.mock import patch
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials

from app.core.security import get_current_user


@pytest.mark.asyncio
async def test_missing_credentials():
    with pytest.raises(HTTPException) as exc:
        await get_current_user(credentials=None)

    assert exc.value.status_code == 401


@pytest.mark.asyncio
async def test_invalid_token():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="invalid-token",
    )

    with patch("app.core.security.initialize_firebase"), \
         patch(
             "app.core.security.auth.verify_id_token",
             side_effect=Exception("Invalid token"),
         ):

        with pytest.raises(HTTPException) as exc:
            await get_current_user(credentials)

    assert exc.value.status_code == 401


@pytest.mark.asyncio
async def test_missing_user_profile():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid-token",
    )

    with patch("app.core.security.initialize_firebase"), \
         patch(
             "app.core.security.auth.verify_id_token",
             return_value={"uid": "test-user"},
         ), \
         patch(
             "app.core.security.UserRepository.get_user",
             return_value=None,
         ):

        with pytest.raises(HTTPException) as exc:
            await get_current_user(credentials)

    assert exc.value.status_code == 401


@pytest.mark.asyncio
async def test_pending_deletion_account():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid-token",
    )

    with patch("app.core.security.initialize_firebase"), \
         patch(
             "app.core.security.auth.verify_id_token",
             return_value={"uid": "test-user"},
         ), \
         patch(
             "app.core.security.UserRepository.get_user",
             return_value={"deletion_status": "pending"},
         ):

        with pytest.raises(HTTPException) as exc:
            await get_current_user(credentials)

    assert exc.value.status_code == 403


@pytest.mark.asyncio
async def test_active_account():
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="valid-token",
    )

    with patch("app.core.security.initialize_firebase"), \
         patch(
             "app.core.security.auth.verify_id_token",
             return_value={
                 "uid": "test-user",
                 "email": "test@example.com",
                 "email_verified": True,
             },
         ), \
         patch(
             "app.core.security.UserRepository.get_user",
             return_value={"deletion_status": "active"},
         ):

        result = await get_current_user(credentials)

    assert result["uid"] == "test-user"
    assert result["email"] == "test@example.com"
    assert result["email_verified"] is True
