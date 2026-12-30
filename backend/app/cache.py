import copy
import json
import logging
import os
import time
from threading import Lock
from typing import Any

from .settings import Settings

try:
    import redis
except ImportError:  # pragma: no cover - optional runtime fallback
    redis = None  # type: ignore[assignment]


logger = logging.getLogger(__name__)
_CACHE_SENTINEL = object()
_KEY_PREFIX = "projectflow:fb:"


class RedisCache:
    """Redis-backed read-through cache with automatic in-memory TTL fallback."""

    def __init__(self, redis_url: str, ttl_seconds: int = 120):
        self.redis_url = redis_url
        self.ttl_seconds = max(5, ttl_seconds)
        self._lock = Lock()
        self._memory: dict[str, tuple[float, Any]] = {}
        self._client: Any | None = None
        self._mode = "memory"
        self._connect()

    def _connect(self) -> None:
        if redis is None or not self.redis_url:
            logger.info("Redis client unavailable; using in-memory TTL cache.")
            return
        if os.getenv("VERCEL") and (
            "127.0.0.1" in self.redis_url or "localhost" in self.redis_url
        ):
            logger.info("Skipping localhost Redis on Vercel; using in-memory TTL cache.")
            return
        try:
            client = redis.Redis.from_url(
                self.redis_url,
                decode_responses=True,
                socket_connect_timeout=0.5,
                socket_timeout=0.5,
            )
            client.ping()
            self._client = client
            self._mode = "redis"
            logger.info("Connected to Redis cache at %s", self.redis_url)
        except Exception as error:
            self._client = None
            self._mode = "memory"
            logger.info(
                "Redis server not reachable at %s (%s); using fast in-memory TTL cache.",
                self.redis_url,
                error,
            )

    @property
    def mode(self) -> str:
        return self._mode

    @staticmethod
    def _normalize_path(path: str) -> str:
        cleaned = "/" + "/".join(part for part in path.split("/") if part)
        return cleaned

    def _key(self, path: str) -> str:
        return f"{_KEY_PREFIX}{self._normalize_path(path)}"

    def get(self, path: str) -> Any:
        key = self._key(path)
        if self._client is not None:
            try:
                raw = self._client.get(key)
                if raw is None:
                    return _CACHE_SENTINEL
                payload = json.loads(raw)
                return payload.get("v")
            except Exception as error:
                logger.warning("Redis GET failed (%s); falling back to memory.", error)
                self._client = None
                self._mode = "memory"

        now = time.monotonic()
        with self._lock:
            entry = self._memory.get(key)
            if entry is None:
                return _CACHE_SENTINEL
            expires_at, value = entry
            if expires_at <= now:
                self._memory.pop(key, None)
                return _CACHE_SENTINEL
            return copy.deepcopy(value)

    def set(self, path: str, value: Any) -> None:
        key = self._key(path)
        if self._client is not None:
            try:
                encoded = json.dumps({"v": value}, ensure_ascii=False)
                self._client.setex(key, self.ttl_seconds, encoded)
                return
            except Exception as error:
                logger.warning("Redis SET failed (%s); falling back to memory.", error)
                self._client = None
                self._mode = "memory"

        expires_at = time.monotonic() + self.ttl_seconds
        with self._lock:
            self._memory[key] = (expires_at, copy.deepcopy(value))

    def invalidate_path(self, path: str) -> None:
        normalized = self._normalize_path(path)
        parts = [part for part in normalized.split("/") if part]
        ancestors = [self._key("/")]
        current = ""
        for part in parts:
            current = f"{current}/{part}"
            ancestors.append(self._key(current))
        child_prefix = f"{self._key(normalized)}/"

        if self._client is not None:
            try:
                keys_to_delete = list(ancestors)
                for child_key in self._client.scan_iter(match=f"{child_prefix}*"):
                    keys_to_delete.append(child_key)
                if keys_to_delete:
                    self._client.delete(*keys_to_delete)
                return
            except Exception as error:
                logger.warning("Redis DEL failed (%s); falling back to memory.", error)
                self._client = None
                self._mode = "memory"

        with self._lock:
            for key in ancestors:
                self._memory.pop(key, None)
            stale_children = [
                k for k in self._memory if k.startswith(child_prefix)
            ]
            for key in stale_children:
                self._memory.pop(key, None)


_CACHE_LOCK = Lock()
_CACHE_INSTANCE: RedisCache | None = None


def get_cache(settings: Settings) -> RedisCache:
    global _CACHE_INSTANCE
    if _CACHE_INSTANCE is not None:
        return _CACHE_INSTANCE
    with _CACHE_LOCK:
        if _CACHE_INSTANCE is None:
            _CACHE_INSTANCE = RedisCache(
                redis_url=settings.redis_url,
                ttl_seconds=settings.redis_cache_ttl_seconds,
            )
        return _CACHE_INSTANCE


def is_cache_miss(value: Any) -> bool:
    return value is _CACHE_SENTINEL
