"""Tests for Vercel serverless readiness and JSON Firebase credentials."""

import base64
import json
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app.cache import RedisCache
from app.firebase import FirebaseConfigurationError, _parse_service_account_json
from app.main import app
from app.settings import Settings


_FAKE_SA = {
    "type": "service_account",
    "project_id": "demo-project",
    "private_key_id": "abc",
    "private_key": "-----BEGIN PRIVATE KEY-----\nTEST\n-----END PRIVATE KEY-----\n",
    "client_email": "firebase@demo-project.iam.gserviceaccount.com",
}


def test_parse_service_account_json_raw_and_base64() -> None:
    raw = json.dumps(_FAKE_SA)
    assert _parse_service_account_json(raw)["project_id"] == "demo-project"

    encoded = base64.b64encode(raw.encode("utf-8")).decode("ascii")
    assert _parse_service_account_json(encoded)["project_id"] == "demo-project"


def test_parse_service_account_json_rejects_invalid_values() -> None:
    with pytest.raises(FirebaseConfigurationError):
        _parse_service_account_json("   ")
    with pytest.raises(FirebaseConfigurationError):
        _parse_service_account_json("not-json-at-all")
    with pytest.raises(FirebaseConfigurationError):
        _parse_service_account_json(json.dumps({"type": "authorized_user"}))


def test_settings_accepts_firebase_service_account_json_without_file() -> None:
    settings = Settings(
        _env_file=None,
        firebase_database_url="https://demo-project-default-rtdb.firebaseio.com",
        firebase_service_account_path=None,
        firebase_service_account_json=json.dumps(_FAKE_SA),
        gemini_api_key="test-key",
    )
    assert settings.has_firebase_service_account_json() is True
    settings.validate_firebase_runtime()
    settings.validate_runtime()


def test_settings_reports_missing_when_neither_path_nor_json_set() -> None:
    settings = Settings(
        _env_file=None,
        firebase_database_url="https://demo-project-default-rtdb.firebaseio.com",
        firebase_service_account_path=None,
        firebase_service_account_json=None,
    )
    with pytest.raises(RuntimeError, match="FIREBASE_SERVICE_ACCOUNT_JSON"):
        settings.validate_firebase_runtime()


def test_cache_skips_localhost_redis_on_vercel(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("VERCEL", "1")
    cache = RedisCache(redis_url="redis://127.0.0.1:6379/0", ttl_seconds=60)
    assert cache.mode == "memory"


def test_gateway_root_and_vercel_json_valid() -> None:
    client = TestClient(app)
    res = client.get("/")
    assert res.status_code == 200
    body = res.json()
    assert body["service"] == "projectflow-api-gateway"
    assert body["status"] == "ok"

    vercel_cfg = Path(__file__).resolve().parents[1] / "vercel.json"
    parsed = json.loads(vercel_cfg.read_text(encoding="utf-8"))
    assert "app/main.py" in parsed["functions"]
