from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store, get_user_story_generator
from app.schemas import UserStoryDraft


class FakeUserStoryStore:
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
        self.requirements = [
            {
                "requirement_id": "req-1",
                "title": "Real-time sync",
                "description": "Sync task updates instantly across clients.",
                "requirement_type": "Functional",
                "priority": "Must have",
                "status": "Approved",
            }
        ]
        self.stories: dict[str, dict[str, Any]] = {}
        self.quota_calls: list[str] = []

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self.projects.get(project_id)

    def list_requirements(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return list(self.requirements)

    def list_user_stories(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return list(self.stories.values())

    def create_user_story(
        self, uid: str, project_id: str, story: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects:
            return None
        story_id = f"story-{len(self.stories) + 1}"
        record = {
            "story_id": story_id,
            **story.model_dump(mode="json"),
            "created_at": "2026-12-19T00:00:00+00:00",
            "updated_at": "2026-12-19T00:00:00+00:00",
        }
        self.stories[story_id] = record
        return record

    def update_user_story(
        self, uid: str, project_id: str, story_id: str, story: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or story_id not in self.stories:
            return None
        record = {
            "story_id": story_id,
            **story.model_dump(mode="json"),
            "created_at": self.stories[story_id]["created_at"],
            "updated_at": "2026-12-19T01:00:00+00:00",
        }
        self.stories[story_id] = record
        return record

    def delete_user_story(
        self, uid: str, project_id: str, story_id: str
    ) -> bool:
        if project_id not in self.projects:
            return False
        return self.stories.pop(story_id, None) is not None

    def reserve_generation(
        self, uid: str, *, limit: int, cooldown_seconds: int
    ) -> None:
        self.quota_calls.append(uid)

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        return None


class FakeUserStoryGenerator:
    async def generate(
        self,
        brief: Any,
        request: Any,
        linked_requirement: dict[str, Any] | None = None,
    ) -> UserStoryDraft:
        assert brief.name == "Inventory Platform"
        assert request.user_role == "Project team member"
        assert linked_requirement is not None
        assert linked_requirement["requirement_id"] == "req-1"
        return UserStoryDraft(
            title="Real-time task updates",
            persona="project team member",
            want="see task changes in real time",
            benefit="I can stay aligned without refreshing the board",
            priority="High",
            story_points=5,
            acceptance_criteria=[
                "Updates appear within two seconds of a change",
                "Changed tasks show a visual indicator",
                "Users can see who made the latest change",
            ],
        )


def _overrides(store: FakeUserStoryStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    app.dependency_overrides[get_user_story_generator] = FakeUserStoryGenerator


def test_user_stories_crud_is_scoped_to_project_and_user() -> None:
    store = FakeUserStoryStore()
    _overrides(store)
    try:
        client = TestClient(app)
        created = client.post(
            "/api/v1/planner/projects/project-1/user-stories",
            json={
                "title": "Real-time task updates",
                "persona": "project team member",
                "want": "see task changes in real time",
                "benefit": "I can stay aligned without refreshing",
                "priority": "High",
                "story_points": 5,
                "acceptance_criteria": [
                    "Updates appear within two seconds",
                    "Changed tasks show an indicator",
                ],
                "requirement_id": "req-1",
                "status": "Approved",
            },
        )
        story_id = created.json()["story_id"]
        listed = client.get(
            "/api/v1/planner/projects/project-1/user-stories"
        )
        updated = client.put(
            f"/api/v1/planner/projects/project-1/user-stories/{story_id}",
            json={
                "title": "Real-time board updates",
                "persona": "project team member",
                "want": "see task changes instantly",
                "benefit": "I stay aligned with the team",
                "priority": "Medium",
                "story_points": 3,
                "acceptance_criteria": ["Updates appear within two seconds"],
                "requirement_id": "req-1",
                "status": "Approved",
            },
        )
        deleted = client.delete(
            f"/api/v1/planner/projects/project-1/user-stories/{story_id}"
        )
    finally:
        app.dependency_overrides.clear()

    assert created.status_code == 201
    assert created.json()["status"] == "Approved"
    assert listed.status_code == 200
    assert listed.json()[0]["title"] == "Real-time task updates"
    assert updated.status_code == 200
    assert updated.json()["story_points"] == 3
    assert deleted.status_code == 200
    assert deleted.json() == {"status": "deleted", "story_id": story_id}


def test_ai_user_story_generation_returns_unsaved_draft_and_reserves_quota() -> None:
    store = FakeUserStoryStore()
    _overrides(store)
    try:
        response = TestClient(app).post(
            "/api/v1/planner/projects/project-1/user-stories/generate",
            json={
                "requirement_id": "req-1",
                "user_role": "Project team member",
                "functionality": "See task changes immediately without refreshing.",
            },
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["title"] == "Real-time task updates"
    assert response.json()["story_points"] == 5
    assert store.stories == {}
    assert store.quota_calls == ["firebase-user-1"]


def test_user_stories_routes_hide_missing_projects_and_invalid_ids() -> None:
    store = FakeUserStoryStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.get("/api/v1/planner/projects/missing/user-stories")
        missing_gen = client.post(
            "/api/v1/planner/projects/missing/user-stories/generate",
            json={
                "user_role": "Project team member",
                "functionality": "Sync tasks.",
            },
        )
        invalid = client.get("/api/v1/planner/projects/bad%23id/user-stories")
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert missing_gen.status_code == 404
    assert invalid.status_code == 404
