from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store


class FakeDashboardStore:
    def __init__(self) -> None:
        self.request: tuple[str, int | None] | None = None
        self.projects = [
            _project("complete-1", "complete", "2026-12-19T10:00:00+00:00"),
            _project("generating-1", "generating", "2026-12-19T09:00:00+00:00"),
            _project("incomplete-1", "incomplete", "2026-12-19T08:00:00+00:00"),
            _project(
                "archived-1",
                "complete",
                "2026-12-19T07:00:00+00:00",
                archived_at="2026-12-19T06:00:00+00:00",
            ),
            _project("complete-2", "complete", "2026-12-19T05:00:00+00:00"),
            _project("complete-3", "complete", "2026-12-19T04:00:00+00:00"),
        ]

    def list_projects(
        self, uid: str, limit: int | None = 50
    ) -> list[dict[str, Any]]:
        self.request = (uid, limit)
        return self.projects if limit is None else self.projects[:limit]


def _project(
    project_id: str,
    status: str,
    updated_at: str,
    *,
    archived_at: str | None = None,
) -> dict[str, Any]:
    return {
        "project_id": project_id,
        "brief": {"name": project_id},
        "status": status,
        "updated_at": updated_at,
        "phases": [{"title": "Discovery"}] if status == "complete" else [],
        "archived_at": archived_at,
    }


def test_dashboard_overview_aggregates_all_user_projects() -> None:
    store = FakeDashboardStore()
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    try:
        response = TestClient(app).get("/api/v1/dashboard/overview")
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert store.request == ("firebase-user-1", None)
    assert response.json() == {
        "total_projects": 6,
        "active_projects": 2,
        "completed_projects": 3,
        "archived_projects": 1,
        "recent_projects": [
            {
                "project_id": "complete-1",
                "name": "complete-1",
                "status": "complete",
                "updated_at": "2026-12-19T10:00:00+00:00",
                "completed_phases": 1,
                "archived": False,
            },
            {
                "project_id": "generating-1",
                "name": "generating-1",
                "status": "generating",
                "updated_at": "2026-12-19T09:00:00+00:00",
                "completed_phases": 0,
                "archived": False,
            },
            {
                "project_id": "incomplete-1",
                "name": "incomplete-1",
                "status": "incomplete",
                "updated_at": "2026-12-19T08:00:00+00:00",
                "completed_phases": 0,
                "archived": False,
            },
            {
                "project_id": "archived-1",
                "name": "archived-1",
                "status": "complete",
                "updated_at": "2026-12-19T07:00:00+00:00",
                "completed_phases": 1,
                "archived": True,
            },
            {
                "project_id": "complete-2",
                "name": "complete-2",
                "status": "complete",
                "updated_at": "2026-12-19T05:00:00+00:00",
                "completed_phases": 1,
                "archived": False,
            },
        ],
    }
