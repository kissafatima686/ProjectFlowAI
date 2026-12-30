from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store, get_requirement_generator
from app.schemas import GeneratedRequirements, RequirementSuggestion


class FakeRequirementStore:
    def __init__(self) -> None:
        self.projects = {
            "project-1": {
                "project_id": "project-1",
                "brief": {
                    "name": "Inventory Platform",
                    "description": "Track inventory across locations.",
                    "project_type": "Software development",
                    "estimated_duration": "1–3 months",
                    "team_size": "1–5 people",
                    "delivery_approach": "Agile / Scrum",
                    "objectives": "Reduce stock errors.",
                    "technologies": ["Flutter"],
                },
            }
        }
        self.requirements: dict[str, dict[str, Any]] = {}
        self.quota_calls: list[str] = []

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self.projects.get(project_id)

    def list_requirements(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return list(self.requirements.values())

    def create_requirements(
        self, uid: str, project_id: str, requirements: list[Any]
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        result = []
        for index, requirement in enumerate(requirements):
            requirement_id = f"req-{len(self.requirements) + index + 1}"
            record = {
                "requirement_id": requirement_id,
                **requirement.model_dump(mode="json"),
                "created_at": "2026-12-18T00:00:00+00:00",
                "updated_at": "2026-12-18T00:00:00+00:00",
            }
            self.requirements[requirement_id] = record
            result.append(record)
        return result

    def update_requirement(
        self, uid: str, project_id: str, requirement_id: str, requirement: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or requirement_id not in self.requirements:
            return None
        record = {
            "requirement_id": requirement_id,
            **requirement.model_dump(mode="json"),
            "created_at": self.requirements[requirement_id]["created_at"],
            "updated_at": "2026-12-18T01:00:00+00:00",
        }
        self.requirements[requirement_id] = record
        return record

    def delete_requirement(
        self, uid: str, project_id: str, requirement_id: str
    ) -> bool:
        if project_id not in self.projects:
            return False
        return self.requirements.pop(requirement_id, None) is not None

    def reserve_generation(
        self, uid: str, *, limit: int, cooldown_seconds: int
    ) -> None:
        self.quota_calls.append(uid)

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        return None


class FakeRequirementGenerator:
    async def generate(self, brief: Any) -> GeneratedRequirements:
        assert brief.name == "Inventory Platform"
        return GeneratedRequirements(
            requirements=[
                RequirementSuggestion(
                    title=f"Requirement {index}",
                    description="The system shall track item quantities.",
                    requirement_type="Functional",
                    priority="Should have",
                )
                for index in range(6)
            ]
        )


def _overrides(store: FakeRequirementStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    app.dependency_overrides[get_requirement_generator] = FakeRequirementGenerator


def test_requirements_crud_is_scoped_to_project_and_user() -> None:
    store = FakeRequirementStore()
    _overrides(store)
    try:
        client = TestClient(app)
        created = client.post(
            "/api/v1/planner/projects/project-1/requirements/bulk",
            json={
                "requirements": [
                    {
                        "title": "Track inventory",
                        "description": "The system shall update item counts.",
                        "requirement_type": "Functional",
                        "priority": "Must have",
                    }
                ]
            },
        )
        requirement_id = created.json()[0]["requirement_id"]
        listed = client.get(
            "/api/v1/planner/projects/project-1/requirements"
        )
        updated = client.put(
            f"/api/v1/planner/projects/project-1/requirements/{requirement_id}",
            json={
                "title": "Track stock",
                "description": "Keep counts up to date.",
                "requirement_type": "Functional",
                "priority": "Should have",
                "status": "In review",
            },
        )
        deleted = client.delete(
            f"/api/v1/planner/projects/project-1/requirements/{requirement_id}"
        )
    finally:
        app.dependency_overrides.clear()

    assert created.status_code == 200
    assert created.json()[0]["status"] == "Draft"
    assert listed.status_code == 200
    assert listed.json()[0]["title"] == "Track inventory"
    assert updated.status_code == 200
    assert updated.json()["status"] == "In review"
    assert deleted.status_code == 200
    assert deleted.json() == {"status": "deleted", "requirement_id": requirement_id}


def test_ai_generation_returns_unsaved_drafts_and_reserves_quota() -> None:
    store = FakeRequirementStore()
    _overrides(store)
    try:
        response = TestClient(app).post(
            "/api/v1/planner/projects/project-1/requirements/generate"
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert len(response.json()["requirements"]) == 6
    assert store.requirements == {}
    assert store.quota_calls == ["firebase-user-1"]


def test_requirements_routes_hide_missing_projects_and_invalid_ids() -> None:
    store = FakeRequirementStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.get(
            "/api/v1/planner/projects/missing/requirements"
        )
        missing_generation = client.post(
            "/api/v1/planner/projects/missing/requirements/generate"
        )
        invalid = client.get(
            "/api/v1/planner/projects/bad%23id/requirements"
        )
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert missing_generation.status_code == 404
    assert invalid.status_code == 404
