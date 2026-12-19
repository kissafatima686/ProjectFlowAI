from threading import Lock

import firebase_admin
from firebase_admin import credentials, db

from .settings import Settings


_APP_NAME = "projectflow-ai-backend"
_APP_LOCK = Lock()


class FirebaseConfigurationError(RuntimeError):
    pass


def get_firebase_app(settings: Settings) -> firebase_admin.App:
    try:
        return firebase_admin.get_app(_APP_NAME)
    except ValueError:
        pass

    if settings.firebase_service_account_path is None:
        raise FirebaseConfigurationError("Firebase Admin credentials are not set.")
    if not settings.firebase_service_account_path.is_file():
        raise FirebaseConfigurationError(
            "The Firebase service-account file does not exist."
        )
    if not settings.firebase_database_url:
        raise FirebaseConfigurationError("FIREBASE_DATABASE_URL is not set.")

    with _APP_LOCK:
        try:
            return firebase_admin.get_app(_APP_NAME)
        except ValueError:
            credential = credentials.Certificate(
                str(settings.firebase_service_account_path)
            )
            return firebase_admin.initialize_app(
                credential,
                {"databaseURL": settings.firebase_database_url},
                name=_APP_NAME,
            )


def reference(path: str, settings: Settings):
    return db.reference(path, app=get_firebase_app(settings))
