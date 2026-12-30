from typing import Any

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from fastapi.security import HTTPAuthorizationCredentials
from pydantic import ValidationError

from app.auth import get_current_claims
from app.main import app, get_profile_store
from app.schemas import OnboardingProfile
from app.settings import Settings


class FakeProfileStore:
    def __init__(self) -> None:
        self.saved: tuple[str, str, OnboardingProfile] | None = None
        self.record: dict[str, Any] | None = None

    def save_onboarding(
        self, uid: str, email: str, profile: OnboardingProfile
    ) -> dict[str, Any]:
        self.saved = (uid, email, profile)
        self.record = {
            **profile.model_dump(),
            "email": email,
            "onboarding_complete": True,
            "created_at": "2026-12-18T00:00:00+00:00",
            "updated_at": "2026-12-18T00:00:00+00:00",
        }
        return self.record

    def get_onboarding_profile(self, uid: str) -> dict[str, Any] | None:
        return self.record


def profile_payload() -> dict[str, str]:
    return {
        "full_name": "  Ayesha Khan ",
        "workspace_name": "  ProjectFlow ",
        "organization_name": "  Example Labs ",
        "team_size": "6–10 people",
        "role": "Project Manager",
    }


def test_onboarding_profile_trims_fields_and_rejects_unknown_role() -> None:
    profile = OnboardingProfile.model_validate(profile_payload())
    assert profile.full_name == "Ayesha Khan"
    assert profile.workspace_name == "ProjectFlow"

    payload = profile_payload()
    payload["role"] = "Administrator"
    with pytest.raises(ValidationError):
        OnboardingProfile.model_validate(payload)


def test_auth_rejects_unverified_email(monkeypatch: pytest.MonkeyPatch) -> None:
    import app.auth as auth_module

    monkeypatch.setattr(auth_module, "get_firebase_app", lambda settings: object())
    monkeypatch.setattr(
        auth_module.auth,
        "verify_id_token",
        lambda token, app, **kwargs: {"uid": "firebase-user-1", "email_verified": False},
    )
    credentials = HTTPAuthorizationCredentials(
        scheme="Bearer",
        credentials="firebase-token",
    )

    with pytest.raises(HTTPException) as error:
        auth_module.get_current_claims(credentials, Settings())

    assert error.value.status_code == 403
    assert error.value.detail == "Verify your email address before continuing."


def test_onboarding_endpoint_saves_only_verified_user_profile() -> None:
    store = FakeProfileStore()
    app.dependency_overrides[get_current_claims] = lambda: {
        "uid": "firebase-user-1",
        "email": "ayesha@example.com",
        "email_verified": True,
    }
    app.dependency_overrides[get_profile_store] = lambda: store
    try:
        response = TestClient(app).put(
            "/api/v1/auth/onboarding",
            json=profile_payload(),
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["status"] == "onboarding_complete"
    assert store.saved is not None
    assert store.saved[0:2] == ("firebase-user-1", "ayesha@example.com")
    assert store.saved[2].full_name == "Ayesha Khan"


def test_profile_endpoint_reports_incomplete_onboarding() -> None:
    store = FakeProfileStore()
    app.dependency_overrides[get_current_claims] = lambda: {
        "uid": "firebase-user-1",
        "email": "ayesha@example.com",
        "email_verified": True,
    }
    app.dependency_overrides[get_profile_store] = lambda: store
    try:
        response = TestClient(app).get("/api/v1/auth/profile")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json() == {"onboarding_complete": False}
