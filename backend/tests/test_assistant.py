from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_assistant_service, get_project_store


class FakeAssistantStore:
    def __init__(self) -> None:
        self.projects = {
            "project-1": {
                "project_id": "project-1",
                "brief": {"name": "Inventory Platform"},
            }
        }
        self.quota_calls: list[str] = []

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self.projects.get(project_id)

    def list_tasks(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [{"task_id": "t-1", "title": "Auth", "status": "In Progress"}]

    def list_sprints(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [{"sprint_id": "s-1", "name": "Sprint 1", "status": "Active"}]

    def list_risks(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [{"risk_id": "r-1", "title": "API limits", "severity": "High"}]

    def list_requirements(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [{"requirement_id": "req-1", "title": "Sync stock"}]

    def reserve_generation(
        self, uid: str, *, limit: int, cooldown_seconds: int
    ) -> None:
        self.quota_calls.append(uid)

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        return None

    def is_shared_member_only(self, uid: str) -> bool:
        return False


class FakeAssistantService:
    async def reply(
        self,
        message: str,
        history: list[Any],
        project_context: dict[str, Any] | None = None,
    ) -> str:
        if project_context is not None:
            return f"Analyzed {project_context['project_name']}: {message}"
        return f"General advice: {message}"


def _overrides(store: FakeAssistantStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    app.dependency_overrides[get_assistant_service] = FakeAssistantService


def test_assistant_chat_with_and_without_project_context() -> None:
    store = FakeAssistantStore()
    _overrides(store)
    try:
        client = TestClient(app)
        with_context = client.post(
            "/api/v1/assistant/chat",
            json={
                "project_id": "project-1",
                "message": "Summarize sprint progress",
                "history": [
                    {"role": "assistant", "content": "Hello!"},
                ],
            },
        )
        general = client.post(
            "/api/v1/assistant/chat",
            json={"message": "How do I run a sprint retro?"},
        )
    finally:
        app.dependency_overrides.clear()

    assert with_context.status_code == 200
    assert with_context.json()["project_name"] == "Inventory Platform"
    assert "Inventory Platform" in with_context.json()["reply"]
    assert general.status_code == 200
    assert general.json()["project_id"] is None
    assert store.quota_calls == ["firebase-user-1", "firebase-user-1"]


def test_assistant_chat_hides_missing_and_invalid_projects() -> None:
    store = FakeAssistantStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.post(
            "/api/v1/assistant/chat",
            json={"project_id": "missing", "message": "Status?"},
        )
        invalid = client.post(
            "/api/v1/assistant/chat",
            json={"project_id": "bad#id", "message": "Status?"},
        )
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert invalid.status_code == 404
