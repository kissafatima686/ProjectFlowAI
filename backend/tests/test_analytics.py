from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store


class FakeAnalyticsStore:
    def __init__(self) -> None:
        self.projects = {
            "project-1": {
                "project_id": "project-1",
                "brief": {"name": "Inventory Platform"},
            }
        }

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self.projects.get(project_id)

    def list_tasks(self, uid: str, project_id: str) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return [
            {
                "task_id": "t-1",
                "title": "Auth flow",
                "status": "Completed",
                "story_points": 5,
                "assignee": "Sarah Kim",
            },
            {
                "task_id": "t-2",
                "title": "Sync engine",
                "status": "In Progress",
                "story_points": 5,
                "assignee": "David Morgan",
            },
        ]

    def list_sprints(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return [
            {
                "sprint_id": "sp-1",
                "name": "Sprint 1",
                "status": "Active",
                "capacity_points": 20,
                "task_ids": ["t-1", "t-2"],
            }
        ]

    def list_risks(self, uid: str, project_id: str) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return [
            {"risk_id": "r-1", "severity": "Critical", "status": "Open"},
            {"risk_id": "r-2", "severity": "High", "status": "Resolved"},
        ]

    def list_requirements(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        return [{"requirement_id": "req-1"}] if project_id in self.projects else None

    def list_user_stories(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        return [{"story_id": "us-1"}] if project_id in self.projects else None


def _overrides(store: FakeAnalyticsStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store


def test_project_analytics_aggregates_tasks_sprints_and_risks() -> None:
    store = FakeAnalyticsStore()
    _overrides(store)
    try:
        response = TestClient(app).get(
            "/api/v1/planner/projects/project-1/analytics"
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    data = response.json()
    assert data["project_name"] == "Inventory Platform"
    assert data["completion_percent"] == 50
    assert data["completed_tasks"] == 1
    assert data["total_tasks"] == 2
    assert data["avg_velocity"] == 5
    assert data["critical_risks"] == 1
    assert data["open_risks"] == 1
    assert data["health_score"] == 65
    assert data["health_label"] == "Good"
    assert data["insight_badge"] == "Risk alert"
    assert len(data["sprint_summaries"]) == 1
    assert len(data["workload"]) == 2


def test_project_analytics_hides_missing_and_invalid_projects() -> None:
    store = FakeAnalyticsStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.get("/api/v1/planner/projects/missing/analytics")
        invalid = client.get("/api/v1/planner/projects/bad%23id/analytics")
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert invalid.status_code == 404
