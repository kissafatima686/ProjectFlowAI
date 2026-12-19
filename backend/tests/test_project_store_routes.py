from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store


class FakeProjectStore:
    def __init__(self) -> None:
        self.projects: dict[str, dict[str, Any]] = {
            "project-1": {
                "project_id": "project-1",
                "status": "complete",
                "archived_at": None,
            },
            "project-2": {
                "project_id": "project-2",
                "status": "incomplete",
                "archived_at": None,
            },
        }
        self.calls: list[tuple[Any, ...]] = []

    def list_projects(self, uid: str, limit: int = 50) -> list[dict[str, Any]]:
        self.calls.append(("list", uid, limit))
        return list(self.projects.values())[:limit]

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        self.calls.append(("get", uid, project_id))
        return self.projects.get(project_id)

    def set_archived(
        self, uid: str, project_id: str, archived: bool
    ) -> dict[str, Any] | None:
        self.calls.append(("archive", uid, project_id, archived))
        project = self.projects.get(project_id)
        if project is None:
            return None
        project["archived_at"] = "2026-01-01T00:00:00+00:00" if archived else None
        return project

    def delete_project(self, uid: str, project_id: str) -> None:
        self.calls.append(("delete", uid, project_id))
        self.projects.pop(project_id, None)


def test_project_routes_scope_list_archive_and_delete_to_authenticated_uid() -> None:
    store = FakeProjectStore()
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    try:
        client = TestClient(app)
        listed = client.get("/api/v1/planner/projects?limit=1")
        archived = client.patch(
            "/api/v1/planner/projects/project-1/archive",
            json={"archived": True},
        )
        deleted = client.delete("/api/v1/planner/projects/project-2")
    finally:
        app.dependency_overrides.clear()

    assert listed.status_code == 200
    assert [project["project_id"] for project in listed.json()] == ["project-1"]
    assert store.calls[0] == ("list", "firebase-user-1", 1)
    assert archived.status_code == 200
    assert archived.json()["archived_at"] == "2026-01-01T00:00:00+00:00"
    assert deleted.status_code == 200
    assert deleted.json() == {"status": "deleted", "project_id": "project-2"}
    assert store.calls[-2:] == [
        ("get", "firebase-user-1", "project-2"),
        ("delete", "firebase-user-1", "project-2"),
    ]


def test_project_routes_reject_invalid_ids_and_unknown_projects() -> None:
    store = FakeProjectStore()
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    try:
        client = TestClient(app)
        invalid = client.patch(
            "/api/v1/planner/projects/bad%23id/archive",
            json={"archived": True},
        )
        missing = client.patch(
            "/api/v1/planner/projects/missing/archive",
            json={"archived": True},
        )
    finally:
        app.dependency_overrides.clear()

    assert invalid.status_code == 404
    assert missing.status_code == 404
