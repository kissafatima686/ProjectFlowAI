import base64
import json
from threading import Lock
from typing import Any

import firebase_admin
from firebase_admin import credentials, db

from .cache import RedisCache, get_cache, is_cache_miss
from .settings import Settings


_APP_NAME = "projectflow-ai-backend"
_APP_LOCK = Lock()


class FirebaseConfigurationError(RuntimeError):
    pass


def _parse_service_account_json(raw_value: str) -> dict[str, Any]:
    cleaned = raw_value.strip()
    if not cleaned:
        raise FirebaseConfigurationError("FIREBASE_SERVICE_ACCOUNT_JSON is empty.")

    candidates = [cleaned]
    try:
        decoded = base64.b64decode(cleaned, validate=True).decode("utf-8").strip()
        if decoded:
            candidates.append(decoded)
    except Exception:
        pass

    for candidate in candidates:
        try:
            payload = json.loads(candidate)
        except json.JSONDecodeError:
            continue
        if isinstance(payload, dict) and payload.get("type") == "service_account":
            return payload

    raise FirebaseConfigurationError(
        "FIREBASE_SERVICE_ACCOUNT_JSON must be valid Firebase service-account JSON "
        "or its base64-encoded value."
    )


def _load_service_account_credential(settings: Settings) -> credentials.Certificate:
    if settings.has_firebase_service_account_json():
        assert settings.firebase_service_account_json is not None
        payload = _parse_service_account_json(
            settings.firebase_service_account_json.get_secret_value()
        )
        return credentials.Certificate(payload)

    if settings.firebase_service_account_path is None:
        raise FirebaseConfigurationError("Firebase Admin credentials are not set.")
    if not settings.firebase_service_account_path.is_file():
        raise FirebaseConfigurationError(
            "The Firebase service-account file does not exist."
        )
    return credentials.Certificate(str(settings.firebase_service_account_path))


def get_firebase_app(settings: Settings) -> firebase_admin.App:
    try:
        return firebase_admin.get_app(_APP_NAME)
    except ValueError:
        pass

    if not settings.firebase_database_url:
        raise FirebaseConfigurationError("FIREBASE_DATABASE_URL is not set.")

    with _APP_LOCK:
        try:
            return firebase_admin.get_app(_APP_NAME)
        except ValueError:
            credential = _load_service_account_credential(settings)
            return firebase_admin.initialize_app(
                credential,
                {"databaseURL": settings.firebase_database_url},
                name=_APP_NAME,
            )


class CachedFirebaseReference:
    """Transparent read-through / write-invalidate cache over a Firebase Reference."""

    def __init__(self, ref: db.Reference, path: str, cache: RedisCache):
        self._ref = ref
        self._path = "/" + "/".join(part for part in path.split("/") if part)
        self._cache = cache

    @property
    def key(self) -> str | None:
        return self._ref.key

    @property
    def path(self) -> str:
        return self._path

    def child(self, subpath: str) -> "CachedFirebaseReference":
        clean_sub = "/".join(part for part in subpath.split("/") if part)
        next_path = f"{self._path}/{clean_sub}" if self._path != "/" else f"/{clean_sub}"
        return CachedFirebaseReference(self._ref.child(subpath), next_path, self._cache)

    def get(self, *args: Any, **kwargs: Any) -> Any:
        if args or kwargs:
            return self._ref.get(*args, **kwargs)
        cached = self._cache.get(self._path)
        if not is_cache_miss(cached):
            return cached
        value = self._ref.get()
        self._cache.set(self._path, value)
        return value

    def set(self, value: Any) -> None:
        self._ref.set(value)
        self._cache.invalidate_path(self._path)
        self._cache.set(self._path, value)

    def update(self, value: dict[str, Any]) -> None:
        self._ref.update(value)
        self._cache.invalidate_path(self._path)

    def delete(self) -> None:
        self._ref.delete()
        self._cache.invalidate_path(self._path)

    def push(self, value: Any = "") -> "CachedFirebaseReference":
        pushed = self._ref.push(value)
        self._cache.invalidate_path(self._path)
        pushed_key = pushed.key or ""
        next_path = f"{self._path}/{pushed_key}" if self._path != "/" else f"/{pushed_key}"
        return CachedFirebaseReference(pushed, next_path, self._cache)

    def transaction(self, transaction_update: Any) -> Any:
        result = self._ref.transaction(transaction_update)
        self._cache.invalidate_path(self._path)
        return result

    def __getattr__(self, name: str) -> Any:
        return getattr(self._ref, name)


def reference(path: str, settings: Settings) -> CachedFirebaseReference:
    raw_ref = db.reference(path, app=get_firebase_app(settings))
    return CachedFirebaseReference(raw_ref, path, get_cache(settings))
