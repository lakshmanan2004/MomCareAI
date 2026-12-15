
import firebase_admin
from firebase_admin import credentials, firestore

from app.core.config import settings


_firebase_app = None
_firestore_client = None


def initialize_firebase():
    global _firebase_app, _firestore_client

    if _firebase_app is not None:
        return _firebase_app

    if not settings.FIREBASE_CREDENTIALS_PATH:
        raise ValueError(
            "FIREBASE_CREDENTIALS_PATH is not configured."
        )

    if not settings.FIREBASE_PROJECT_ID:
        raise ValueError(
            "FIREBASE_PROJECT_ID is not configured."
        )

    credential = credentials.Certificate(
        settings.FIREBASE_CREDENTIALS_PATH
    )

    _firebase_app = firebase_admin.initialize_app(
        credential,
        {
            "projectId": settings.FIREBASE_PROJECT_ID,
        },
    )

    _firestore_client = firestore.client(
        app=_firebase_app
    )

    return _firebase_app


def get_firestore_client():
    if _firestore_client is None:
        raise RuntimeError(
            "Firebase is not initialized."
        )

    return _firestore_client
