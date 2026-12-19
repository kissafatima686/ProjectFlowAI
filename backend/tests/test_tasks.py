from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store


class FakeTaskStore:
    def __init__(self) -> None:
        self.projects = {"project-1": {"project_id": "project-1"}}
        self.tasks: dict[str, dict[str, Any]] = {}

    def list_tasks(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return list(self.tasks.values())

    def create_task(
        self, uid: str, project_id: str, task: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects:
            return None
        task_id = f"task-{len(self.tasks) + 1}"
        record = {
            "task_id": task_id,
            **task.model_dump(mode="json"),
            "created_at": "2026-12-19T00:00:00+00:00",
            "updated_at": "2026-12-19T00:00:00+00:00",
        }
        self.tasks[task_id] = record
        return record

    def update_task(
        self, uid: str, project_id: str, task_id: str, task: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or task_id not in self.tasks:
            return None
        record = {
            "task_id": task_id,
            **task.model_dump(mode="json"),
            "created_at": self.tasks[task_id]["created_at"],
            "updated_at": "2026-12-19T01:00:00+00:00",
        }
        self.tasks[task_id] = record
        return record

    def update_task_status(
        self, uid: str, project_id: str, task_id: str, new_status: str
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or task_id not in self.tasks:
            return None
        record = {
            **self.tasks[task_id],
            "status": new_status,
            "updated_at": "2026-12-19T02:00:00+00:00",
        }
        self.tasks[task_id] = record
        return record

    def delete_task(self, uid: str, project_id: str, task_id: str) -> bool:
        if project_id not in self.projects:
            return False
        return self.tasks.pop(task_id, None) is not None


def _overrides(store: FakeTaskStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store


def test_tasks_crud_and_status_patch() -> None:
    store = FakeTaskStore()
    _overrides(store)
    try:
        client = TestClient(app)
        created = client.post(
            "/api/v1/planner/projects/project-1/tasks",
            json={
                "title": "Set up authentication flow",
                "description": "Configure Firebase login and token refresh.",
                "status": "To Do",
                "priority": "High",
                "assignee": "SK",
                "due_date": "2026-12-28",
                "story_points": 5,
            },
        )
        task_id = created.json()["task_id"]
        listed = client.get("/api/v1/planner/projects/project-1/tasks")
        moved = client.patch(
            f"/api/v1/planner/projects/project-1/tasks/{task_id}/status",
            json={"status": "In Progress"},
        )
        updated = client.put(
            f"/api/v1/planner/projects/project-1/tasks/{task_id}",
            json={
                "title": "Set up auth & onboarding",
                "description": "Updated scope.",
                "status": "In Review",
                "priority": "Critical",
                "assignee": "DM",
                "due_date": "2026-12-30",
                "story_points": 8,
            },
        )
        deleted = client.delete(
            f"/api/v1/planner/projects/project-1/tasks/{task_id}"
        )
    finally:
        app.dependency_overrides.clear()

    assert created.status_code == 201
    assert created.json()["status"] == "To Do"
    assert listed.status_code == 200
    assert listed.json()[0]["title"] == "Set up authentication flow"
    assert moved.status_code == 200
    assert moved.json()["status"] == "In Progress"
    assert updated.status_code == 200
    assert updated.json()["priority"] == "Critical"
    assert deleted.status_code == 200
    assert deleted.json() == {"status": "deleted", "task_id": task_id}


def test_tasks_routes_hide_missing_projects_and_invalid_ids() -> None:
    store = FakeTaskStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.get("/api/v1/planner/projects/missing/tasks")
        missing_patch = client.patch(
            "/api/v1/planner/projects/project-1/tasks/missing-task/status",
            json={"status": "Completed"},
        )
        invalid = client.get("/api/v1/planner/projects/bad%23id/tasks")
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert missing_patch.status_code == 404
    assert invalid.status_code == 404
