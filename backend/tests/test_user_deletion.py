
import pytest
import asyncio
from unittest.mock import patch
from fastapi import HTTPException

from app.api.v1.endpoints.users import (
    delete_account as delete_account_endpoint,
    retry_account_deletion,
)
from app.services.user_service import UserService


@patch("app.services.user_service.UserRepository")
@patch("app.services.user_service.auth.delete_user")
def test_successful_account_deletion(mock_auth_delete, mock_repo):
    mock_repo.get_user.return_value = {"uid": "test-user"}
    mock_repo.delete_user.return_value = True

    result = UserService.delete_account("test-user")

    assert result["success"] is True

    mock_repo.create_deletion_request.assert_called_once_with(
        "test-user"
    )
    mock_auth_delete.assert_called_once_with("test-user")
    mock_repo.delete_user.assert_called_once_with("test-user")

    final_update = mock_repo.update_deletion_request.call_args[0][1]

    assert final_update["status"] == "completed"
    assert final_update["cleanup_completed"] is True


@patch("app.services.user_service.UserRepository")
@patch("app.services.user_service.auth.delete_user")
def test_auth_deletion_failure(mock_auth_delete, mock_repo):
    mock_repo.get_user.return_value = {"uid": "test-user"}
    mock_auth_delete.side_effect = Exception("Auth failure")

    with pytest.raises(HTTPException) as exc:
        UserService.delete_account("test-user")

    assert exc.value.status_code == 500

    mock_repo.update_user.assert_called_with(
        "test-user",
        {"deletion_status": "cleanup_pending"}
    )

    final_update = mock_repo.update_deletion_request.call_args[0][1]

    assert final_update["status"] == "cleanup_pending"


@patch("app.services.user_service.UserRepository")
@patch("app.services.user_service.auth.delete_user")
def test_firestore_cleanup_failure(mock_auth_delete, mock_repo):
    mock_repo.get_user.return_value = {"uid": "test-user"}
    mock_repo.delete_user.side_effect = Exception(
        "Firestore cleanup failure"
    )

    with pytest.raises(HTTPException) as exc:
        UserService.delete_account("test-user")

    assert exc.value.status_code == 500

    updates = [
        call.args[1]
        for call in mock_repo.update_deletion_request.call_args_list
    ]

    assert all(update.get("auth_deleted") is not True for update in updates)
    assert updates[-1]["status"] == "cleanup_pending"
    assert updates[-1]["error"] == (
        "Account data cleanup failed; retry is available."
    )
    mock_auth_delete.assert_not_called()


@patch("app.services.user_service.UserRepository")
@patch("app.services.user_service.auth.delete_user")
def test_missing_user_profile(mock_auth_delete, mock_repo):
    mock_repo.get_user.return_value = None

    with pytest.raises(HTTPException) as exc:
        UserService.delete_account("missing-user")

    assert exc.value.status_code == 404

    mock_repo.create_deletion_request.assert_not_called()
    mock_auth_delete.assert_not_called()


def test_delete_endpoint_requires_recent_authentication():
    with pytest.raises(HTTPException) as exc:
        asyncio.run(delete_account_endpoint({"uid": "test-user", "auth_time": 1}))

    assert exc.value.status_code == 403
    assert "sign in again" in exc.value.detail.lower()


@patch("app.api.v1.endpoints.users.UserService.delete_account")
def test_delete_endpoint_allows_recent_authentication(mock_delete):
    mock_delete.return_value = {"success": True, "status": "completed"}

    result = asyncio.run(
        delete_account_endpoint(
            {"uid": "test-user", "auth_time": int(__import__("time").time())}
        )
    )

    assert result["success"] is True
    mock_delete.assert_called_once_with(uid="test-user")


@patch("app.api.v1.endpoints.users.UserService.delete_account")
def test_deletion_retry_endpoint_resumes_partial_cleanup(mock_delete):
    mock_delete.return_value = {"success": True, "status": "completed"}
    result = asyncio.run(
        retry_account_deletion(
            {"uid": "test-user", "auth_time": int(__import__("time").time())}
        )
    )
    assert result["status"] == "completed"
    mock_delete.assert_called_once_with(uid="test-user")
