from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_claims, get_current_uid
from app.main import app, get_profile_store, get_project_store


class FakeProfileSettingsStore:
    def __init__(self) -> None:
        self.settings: dict[str, Any] = {
            "email": "alex@example.com",
            "full_name": "Alex Rivera",
            "workspace_name": "Product Delivery",
            "organization_name": "ProjectFlow",
            "role": "Project Manager",
            "email_notifications": True,
            "risk_alerts": True,
            "sprint_reminders": True,
            "ai_auto_suggestions": True,
            "default_delivery_approach": "Agile / Scrum",
        }
        self.read_ids: set[str] = set()

    def get_settings(self, uid: str, email: str = "") -> dict[str, Any]:
        return dict(self.settings)

    def update_settings(
        self, uid: str, email: str, update: Any
    ) -> dict[str, Any]:
        self.settings = {"email": email or self.settings["email"], **update.model_dump(mode="json")}
        return dict(self.settings)

    def get_read_notification_ids(self, uid: str) -> set[str]:
        return set(self.read_ids)

    def mark_notifications_read(
        self, uid: str, notification_ids: list[str]
    ) -> None:
        self.read_ids.update(notification_ids)


class FakeNotificationProjectStore:
    def list_projects(self, uid: str, limit: int | None = 50) -> list[dict[str, Any]]:
        return [
            {
                "project_id": "project-1",
                "status": "complete",
                "updated_at": "2026-12-19T00:00:00+00:00",
                "brief": {"name": "Inventory Platform"},
            }
        ]

    def list_risks(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [
            {
                "risk_id": "risk-1",
                "title": "Offline sync conflict",
                "description": "Needs architecture spike.",
                "severity": "Critical",
                "status": "Open",
                "updated_at": "2026-12-19T01:00:00+00:00",
            }
        ]

    def list_sprints(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [
            {
                "sprint_id": "sprint-1",
                "name": "Sprint 1",
                "status": "Active",
                "end_date": "2027-01-02",
                "updated_at": "2026-12-19T02:00:00+00:00",
            }
        ]


def _overrides(
    profile_store: FakeProfileSettingsStore,
    project_store: FakeNotificationProjectStore,
) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_current_claims] = lambda: {
        "uid": "firebase-user-1",
        "email": "alex@example.com",
    }
    app.dependency_overrides[get_profile_store] = lambda: profile_store
    app.dependency_overrides[get_project_store] = lambda: project_store


def test_settings_get_and_put() -> None:
    profile_store = FakeProfileSettingsStore()
    project_store = FakeNotificationProjectStore()
    _overrides(profile_store, project_store)
    try:
        client = TestClient(app)
        fetched = client.get("/api/v1/settings")
        updated = client.put(
            "/api/v1/settings",
            json={
                "full_name": "Alex Chen",
                "workspace_name": "Core Mobile",
                "organization_name": "ProjectFlow Inc",
                "role": "Team Lead",
                "email_notifications": False,
                "risk_alerts": True,
                "sprint_reminders": False,
                "ai_auto_suggestions": True,
                "default_delivery_approach": "Kanban",
            },
        )
    finally:
        app.dependency_overrides.clear()

    assert fetched.status_code == 200
    assert fetched.json()["full_name"] == "Alex Rivera"
    assert updated.status_code == 200
    assert updated.json()["full_name"] == "Alex Chen"
    assert updated.json()["email_notifications"] is False
    assert updated.json()["default_delivery_approach"] == "Kanban"


def test_notifications_list_and_mark_read() -> None:
    profile_store = FakeProfileSettingsStore()
    project_store = FakeNotificationProjectStore()
    _overrides(profile_store, project_store)
    try:
        client = TestClient(app)
        listed = client.get("/api/v1/notifications")
        first_id = listed.json()[0]["notification_id"]
        marked_one = client.post(f"/api/v1/notifications/{first_id}/read")
        after_one = client.get("/api/v1/notifications")
        marked_all = client.post("/api/v1/notifications/read-all")
        after_all = client.get("/api/v1/notifications")
    finally:
        app.dependency_overrides.clear()

    assert listed.status_code == 200
    assert len(listed.json()) == 2
    assert listed.json()[0]["read"] is False
    assert marked_one.status_code == 200
    assert after_one.json()[0]["read"] is True
    assert after_one.json()[1]["read"] is False
    assert marked_all.status_code == 200
    assert all(item["read"] is True for item in after_all.json())
