from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store


class FakeSprintStore:
    def __init__(self) -> None:
        self.projects = {"project-1": {"project_id": "project-1"}}
        self.sprints: dict[str, dict[str, Any]] = {}

    def list_sprints(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return list(self.sprints.values())

    def create_sprint(
        self, uid: str, project_id: str, sprint: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects:
            return None
        sprint_id = f"sprint-{len(self.sprints) + 1}"
        record = {
            "sprint_id": sprint_id,
            **sprint.model_dump(mode="json"),
            "created_at": "2026-12-19T00:00:00+00:00",
            "updated_at": "2026-12-19T00:00:00+00:00",
        }
        self.sprints[sprint_id] = record
        return record

    def update_sprint(
        self, uid: str, project_id: str, sprint_id: str, sprint: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or sprint_id not in self.sprints:
            return None
        record = {
            "sprint_id": sprint_id,
            **sprint.model_dump(mode="json"),
            "created_at": self.sprints[sprint_id]["created_at"],
            "updated_at": "2026-12-19T01:00:00+00:00",
        }
        self.sprints[sprint_id] = record
        return record

    def update_sprint_status(
        self, uid: str, project_id: str, sprint_id: str, new_status: str
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or sprint_id not in self.sprints:
            return None
        record = {
            **self.sprints[sprint_id],
            "status": new_status,
            "updated_at": "2026-12-19T02:00:00+00:00",
        }
        self.sprints[sprint_id] = record
        return record

    def delete_sprint(self, uid: str, project_id: str, sprint_id: str) -> bool:
        if project_id not in self.projects:
            return False
        return self.sprints.pop(sprint_id, None) is not None


def _overrides(store: FakeSprintStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store


def test_sprints_crud_and_status_patch() -> None:
    store = FakeSprintStore()
    _overrides(store)
    try:
        client = TestClient(app)
        created = client.post(
            "/api/v1/planner/projects/project-1/sprints",
            json={
                "name": "Sprint 1 — Core Experience",
                "goal": "Deliver essential task workflows.",
                "start_date": "2026-12-19",
                "end_date": "2027-01-02",
                "capacity_points": 60,
                "status": "Active",
                "task_ids": ["task-1", "task-2"],
            },
        )
        sprint_id = created.json()["sprint_id"]
        listed = client.get("/api/v1/planner/projects/project-1/sprints")
        updated = client.put(
            f"/api/v1/planner/projects/project-1/sprints/{sprint_id}",
            json={
                "name": "Sprint 1 — Core Experience",
                "goal": "Deliver task workflows and offline sync.",
                "start_date": "2026-12-19",
                "end_date": "2027-01-02",
                "capacity_points": 65,
                "status": "Active",
                "task_ids": ["task-1", "task-2", "task-3"],
            },
        )
        completed = client.patch(
            f"/api/v1/planner/projects/project-1/sprints/{sprint_id}/status",
            json={"status": "Completed"},
        )
        deleted = client.delete(
            f"/api/v1/planner/projects/project-1/sprints/{sprint_id}"
        )
    finally:
        app.dependency_overrides.clear()

    assert created.status_code == 201
    assert created.json()["task_ids"] == ["task-1", "task-2"]
    assert listed.status_code == 200
    assert listed.json()[0]["name"] == "Sprint 1 — Core Experience"
    assert updated.status_code == 200
    assert updated.json()["capacity_points"] == 65
    assert completed.status_code == 200
    assert completed.json()["status"] == "Completed"
    assert deleted.status_code == 200
    assert deleted.json() == {"status": "deleted", "sprint_id": sprint_id}


def test_sprints_routes_hide_missing_projects_and_invalid_ids() -> None:
    store = FakeSprintStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.get("/api/v1/planner/projects/missing/sprints")
        missing_patch = client.patch(
            "/api/v1/planner/projects/project-1/sprints/missing-sprint/status",
            json={"status": "Active"},
        )
        invalid = client.get("/api/v1/planner/projects/bad%23id/sprints")
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert missing_patch.status_code == 404
    assert invalid.status_code == 404
