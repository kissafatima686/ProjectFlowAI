"""Comprehensive Security Testing Suite for ProjectFlow AI Backend."""

import base64
from pathlib import Path
from typing import Any

import pytest
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials
from fastapi.testclient import TestClient
from firebase_admin import auth as fb_auth

from app.auth import get_current_claims, get_current_uid
from app.firebase_store import ProjectReadOnlyError
from app.gemini_receipt import evaluate_receipt, hash_txn_id
from app.schemas import OnboardingProfile, ProjectBrief, ReceiptExtraction, TaskCreate
from app.settings import Settings, get_settings
from gateway.main import app as gateway_app
from services.auth_service.router import get_receipt_verifier
from shared.dependencies import get_profile_store, get_project_store


class _SecureFakeProjectStore:
    def __init__(self) -> None:
        self._owner_projects = {
            "owner-1": {
                "proj-secret-1": {
                    "project_id": "proj-secret-1",
                    "brief": {
                        "name": "Owner Private Project",
                        "description": "Confidential roadmap",
                        "project_type": "Software development",
                        "estimated_duration": "1–3 months",
                        "team_size": "1–5 people",
                        "delivery_approach": "Agile / Scrum",
                        "objectives": "Keep tenant isolated",
                        "technologies": ["Flutter"],
                    },
                    "phases": [],
                    "assumptions": [],
                    "status": "complete",
                    "created_at": "2026-12-01T00:00:00+00:00",
                    "updated_at": "2026-12-01T00:00:00+00:00",
                }
            }
        }
        self._shared_readonly = {"member-1": {"proj-secret-1"}}

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self._owner_projects.get(uid, {}).get(project_id)

    def list_projects(self, uid: str, limit: int | None = 50) -> list[dict[str, Any]]:
        return list(self._owner_projects.get(uid, {}).values())

    def list_tasks(self, uid: str, project_id: str) -> list[dict[str, Any]] | None:
        if project_id not in self._owner_projects.get(uid, {}):
            return None
        return []

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        if project_id in self._shared_readonly.get(uid, set()):
            raise ProjectReadOnlyError("Read-only access: Owner/Manager required.")

    def is_shared_member_only(self, uid: str) -> bool:
        return uid in self._shared_readonly


class _DummyProfileStore:
    def __init__(self) -> None:
        self.used_txns: set[str] = set()

    def is_exempt_member(self, uid: str) -> bool:
        return uid == "member-1"

    def get_subscription(self, uid: str) -> dict[str, Any] | None:
        return None

    def is_transaction_used(self, txn_hash: str) -> bool:
        return txn_hash in self.used_txns

    def activate_subscription(self, uid: str, txn_hash: str, record: dict) -> dict:
        self.used_txns.add(txn_hash)
        return {**record, "is_active": True, "status": "active", "verified_at": "2026-12-30T00:00:00Z"}


class _DummyVerifier:
    async def extract(self, image_bytes: bytes, mime_type: str) -> ReceiptExtraction:
        return ReceiptExtraction(
            is_payment_receipt=True,
            amount_pkr=1000.0,
            currency="PKR",
            transaction_date="2026-12-30",
            transaction_time="10:00 AM",
            transaction_id="SEC-TXN-10001",
            sender_name="Test User",
            recipient_name="ProjectFlow AI",
            recipient_account="03001234567",
            payment_status="Successful",
        )


def test_sec_unauthenticated_requests_are_rejected_with_401() -> None:
    gateway_app.dependency_overrides.clear()
    client = TestClient(gateway_app)
    protected = [
        ("GET", "/api/v1/auth/profile"),
        ("GET", "/api/v1/planner/projects"),
        ("GET", "/api/v1/dashboard/overview"),
        ("GET", "/api/v1/settings"),
        ("GET", "/api/v1/notifications"),
        ("GET", "/api/v1/team"),
        ("GET", "/api/v1/subscription/status"),
        ("POST", "/api/v1/assistant/chat"),
    ]
    for method, path in protected:
        resp = client.request(method, path)
        assert resp.status_code == 401, f"{method} {path} returned {resp.status_code}"
        assert "bearer" in resp.headers.get("www-authenticate", "").lower()


def test_sec_invalid_expired_and_revoked_tokens_return_401(monkeypatch: pytest.MonkeyPatch) -> None:
    import app.auth as auth_module

    monkeypatch.setattr(auth_module, "get_firebase_app", lambda s: object())
    creds = HTTPAuthorizationCredentials(scheme="Bearer", credentials="forged-jwt")

    for exc_factory in (
        lambda: fb_auth.InvalidIdTokenError("bad sig"),
        lambda: fb_auth.ExpiredIdTokenError("expired", None),
        lambda: fb_auth.RevokedIdTokenError("revoked"),
        lambda: ValueError("malformed"),
    ):
        def _fail(token: str, app: Any, **kwargs: Any) -> Any:
            raise exc_factory()

        monkeypatch.setattr(auth_module.auth, "verify_id_token", _fail)
        with pytest.raises(HTTPException) as err:
            get_current_claims(creds, Settings())
        assert err.value.status_code == 401


def test_sec_idor_cross_user_project_isolation() -> None:
    store = _SecureFakeProjectStore()
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    gateway_app.dependency_overrides[get_current_uid] = lambda: "attacker-uid"
    try:
        client = TestClient(gateway_app)
        assert client.get("/api/v1/planner/projects/proj-secret-1").status_code == 404
        assert client.get("/api/v1/planner/projects/proj-secret-1/tasks").status_code == 404
        assert client.delete("/api/v1/planner/projects/proj-secret-1").status_code == 404
        assert client.get("/api/v1/planner/projects/proj-secret-1/analytics").status_code == 404
    finally:
        gateway_app.dependency_overrides.clear()


def test_sec_read_only_member_blocked_from_ai_assistant() -> None:
    store = _SecureFakeProjectStore()
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    gateway_app.dependency_overrides[get_current_uid] = lambda: "member-1"
    try:
        client = TestClient(gateway_app)
        res_proj = client.post(
            "/api/v1/assistant/chat",
            json={"project_id": "proj-secret-1", "message": "Summarize"},
        )
        res_gen = client.post(
            "/api/v1/assistant/chat",
            json={"message": "Give project advice"},
        )
        assert res_proj.status_code == 403
        assert res_gen.status_code == 403
    finally:
        gateway_app.dependency_overrides.clear()


def test_sec_firebase_key_and_path_traversal_injection_blocked() -> None:
    store = _SecureFakeProjectStore()
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    gateway_app.dependency_overrides[get_current_uid] = lambda: "owner-1"
    try:
        client = TestClient(gateway_app)
        for bad_id in ("bad#id", "bad$id", "a.b", "x[0]", "x]y"):
            resp = client.get(f"/api/v1/planner/projects/{bad_id.replace('#', '%23')}")
            assert resp.status_code == 404, f"bad_id={bad_id} returned {resp.status_code}"
        traversal = client.get("/api/v1/planner/projects/..%2Fusers%2Fother")
        assert traversal.status_code in (400, 404)
    finally:
        gateway_app.dependency_overrides.clear()


def test_sec_join_project_xss_and_invite_path_injection_neutralized() -> None:
    client = TestClient(gateway_app)
    xss_payload = "<script>alert('xss')</script>"
    resp = client.get("/join-project", params={"invite": xss_payload, "token": xss_payload})
    assert resp.status_code == 200
    assert "<script>alert('xss')</script>" not in resp.text


def test_sec_cors_rejects_untrusted_origin_and_allows_localhost() -> None:
    client = TestClient(gateway_app)
    evil = client.options(
        "/api/v1/services",
        headers={
            "Origin": "https://evil-attacker.example",
            "Access-Control-Request-Method": "GET",
        },
    )
    assert evil.headers.get("access-control-allow-origin") != "https://evil-attacker.example"

    local = client.options(
        "/api/v1/services",
        headers={
            "Origin": "http://localhost:5173",
            "Access-Control-Request-Method": "GET",
        },
    )
    assert local.headers.get("access-control-allow-origin") == "http://localhost:5173"


def test_sec_mass_assignment_extra_fields_forbidden() -> None:
    with pytest.raises(Exception):
        OnboardingProfile.model_validate(
            {
                "full_name": "Attacker",
                "workspace_name": "WS",
                "organization_name": "Org",
                "team_size": "1–5 people",
                "role": "Project Manager",
                "is_admin": True,
                "subscription_active": True,
            }
        )
    with pytest.raises(Exception):
        ProjectBrief.model_validate(
            {
                "name": "Test",
                "description": "Desc",
                "project_type": "Software development",
                "estimated_duration": "1–3 months",
                "team_size": "1–5 people",
                "delivery_approach": "Agile / Scrum",
                "objectives": "Obj",
                "uid": "spoofed-victim-uid",
            }
        )
    with pytest.raises(Exception):
        TaskCreate.model_validate({"title": "T", "owner_override": "admin"})


def test_sec_receipt_upload_rejects_bad_base64_oversized_and_bad_mime() -> None:
    profile_store = _DummyProfileStore()
    gateway_app.dependency_overrides[get_current_uid] = lambda: "owner-1"
    gateway_app.dependency_overrides[get_profile_store] = lambda: profile_store
    gateway_app.dependency_overrides[get_receipt_verifier] = _DummyVerifier
    gateway_app.dependency_overrides[get_settings] = lambda: Settings(
        subscription_amount_pkr=1000,
        subscription_recipient_name="ProjectFlow AI",
        subscription_recipient_account="03001234567",
    )
    try:
        client = TestClient(gateway_app)
        bad_b64 = client.post(
            "/api/v1/subscription/verify-screenshot",
            json={
                "image_base64": "!!!not-valid-base64!!!",
                "mime_type": "image/png",
                "filename": "x.png",
                "payment_method": "JazzCash",
            },
        )
        assert bad_b64.status_code == 400

        bad_mime = client.post(
            "/api/v1/subscription/verify-screenshot",
            json={
                "image_base64": base64.b64encode(b"fake-script-bytes-1234567890").decode(),
                "mime_type": "text/html",
                "filename": "exploit.html",
                "payment_method": "JazzCash",
            },
        )
        assert bad_mime.status_code == 422

        too_big = base64.b64encode(b"A" * (5 * 1024 * 1024 + 10)).decode()
        oversized = client.post(
            "/api/v1/subscription/verify-screenshot",
            json={
                "image_base64": too_big,
                "mime_type": "image/png",
                "filename": "huge.png",
                "payment_method": "JazzCash",
            },
        )
        assert oversized.status_code == 413

        # Confirm txn hash is SHA-256 (not raw reversible ID)
        digest = hash_txn_id("SEC-TXN-10001")
        assert len(digest) == 64 and "SEC-TXN-10001" not in digest
    finally:
        gateway_app.dependency_overrides.clear()


def test_sec_no_hardcoded_secrets_in_flutter_client() -> None:
    lib_root = Path(__file__).resolve().parents[2] / "lib"
    assert lib_root.is_dir()
    forbidden_markers = ("AIzaSy", "BEGIN PRIVATE KEY", "client_secret", "GEMINI_API_KEY=")
    findings: list[str] = []
    for dart_file in lib_root.rglob("*.dart"):
        text = dart_file.read_text(encoding="utf-8", errors="ignore")
        for marker in forbidden_markers:
            if marker in text:
                findings.append(f"{dart_file.name}: {marker}")
    assert findings == [], f"Potential secrets found in Flutter client: {findings}"
