from copy import deepcopy
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.auth import get_current_claims, get_current_uid
import app.firebase_store as project_store_module
import app.workspace_store as workspace_store_module
from app.main import app, get_workspace_store
from app.firebase_store import FirebaseProjectStore
from app.schemas import ProjectBrief
from app.settings import Settings
from app.workspace_store import (
    FirebaseWorkspaceStore,
    InvitationInvalid,
    WorkspacePermissionDenied,
)


class MemoryDatabase:
    def __init__(self) -> None:
        self.data: dict[str, Any] = {}
        self.push_count = 0

    def reference(self, path: str, settings: Settings) -> "MemoryReference":
        return MemoryReference(self, path.strip("/"))


class MemoryReference:
    def __init__(self, database: MemoryDatabase, path: str):
        self.database = database
        self.path = path

    @property
    def key(self) -> str | None:
        return self.path.rsplit("/", 1)[-1] if self.path else None

    def child(self, path: str) -> "MemoryReference":
        return MemoryReference(
            self.database, "/".join(part for part in (self.path, path) if part)
        )

    def push(self) -> "MemoryReference":
        self.database.push_count += 1
        return self.child(f"generated-{self.database.push_count}")

    def get(self) -> Any:
        value: Any = self.database.data
        for part in self.path.split("/") if self.path else []:
            if not isinstance(value, dict):
                return None
            value = value.get(part)
        return deepcopy(value)

    def set(self, value: Any) -> None:
        self._write(self.path, value)

    def update(self, updates: dict[str, Any]) -> None:
        for path, value in updates.items():
            target = "/".join(part for part in (self.path, path) if part)
            self._write(target, value)

    def delete(self) -> None:
        self.set(None)

    def transaction(self, update_fn: Any) -> Any:
        self.set(update_fn(self.get()))
        return self.get()

    def _write(self, path: str, value: Any) -> None:
        if not path:
            self.database.data = deepcopy(value) if value is not None else {}
            return
        parts = path.split("/")
        node = self.database.data
        for part in parts[:-1]:
            child = node.get(part)
            if not isinstance(child, dict):
                child = {}
                node[part] = child
            node = child
        if value is None:
            node.pop(parts[-1], None)
        else:
            node[parts[-1]] = deepcopy(value)


def _patch_reference(monkeypatch: pytest.MonkeyPatch, database: MemoryDatabase) -> None:
    monkeypatch.setattr(workspace_store_module, "reference", database.reference)
    monkeypatch.setattr(project_store_module, "reference", database.reference)


def _profile(uid: str, email: str, name: str) -> dict[str, str]:
    return {
        "full_name": name,
        "email": email,
        "workspace_name": f"{name}'s workspace",
        "organization_name": "Example",
    }


def test_legacy_projects_migrate_to_personal_workspace(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    database = MemoryDatabase()
    database.data = {
        "users": {
            "owner-1": {
                "profile": _profile("owner-1", "owner@example.com", "Owner"),
                "projects": {"project-1": {"status": "complete", "phases": {}}},
            }
        }
    }
    _patch_reference(monkeypatch, database)

    workspace = FirebaseWorkspaceStore(Settings()).ensure_personal_workspace(
        "owner-1", _profile("owner-1", "owner@example.com", "Owner")
    )

    assert workspace["active_workspace_id"] == "owner-1"
    assert database.data["workspaces"]["owner-1"]["projects"]["project-1"][
        "status"
    ] == "complete"
    assert "projects" not in database.data["users"]["owner-1"]
    assert database.data["users"]["owner-1"]["workspaces"]["owner-1"]["role"] == "owner"


def test_invitation_is_email_bound_single_use_and_shared_projects_are_visible(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    database = MemoryDatabase()
    _patch_reference(monkeypatch, database)
    store = FirebaseWorkspaceStore(Settings())
    store.ensure_personal_workspace(
        "owner-1", _profile("owner-1", "owner@example.com", "Owner")
    )
    store.ensure_personal_workspace(
        "member-1", _profile("member-1", "member@example.com", "Member")
    )

    invitation = store.create_invitation("owner-1", " Member@Example.com ")
    with pytest.raises(InvitationInvalid, match="email address"):
        store.accept_invitation(
            "member-1",
            "another@example.com",
            invitation["invitation_id"],
            invitation["token"],
        )

    accepted = store.accept_invitation(
        "member-1",
        "member@example.com",
        invitation["invitation_id"],
        invitation["token"],
    )
    assert accepted["workspace_id"] == "owner-1"
    assert database.data["users"]["member-1"]["profile"]["workspace_id"] == "owner-1"
    assert store.get_team("owner-1")["members"][-1]["role"] == "member"
    assert {
        workspace["workspace_id"]
        for workspace in store.available_workspaces("member-1")
    } == {"member-1", "owner-1"}
    store.set_active_workspace("member-1", "member-1")
    assert store.active_workspace("member-1")["role"] == "owner"
    store.set_active_workspace("member-1", "owner-1")

    with pytest.raises(InvitationInvalid, match="already been used"):
        store.accept_invitation(
            "member-2",
            "member@example.com",
            invitation["invitation_id"],
            invitation["token"],
        )

    projects = FirebaseProjectStore(Settings())
    brief = ProjectBrief(
        name="Shared project",
        description="A project accessible to the workspace.",
        project_type="Software development",
        estimated_duration="1–3 months",
        team_size="1–5 people",
        delivery_approach="Agile / Scrum",
        objectives="Share project access.",
        technologies=["Flutter"],
    )
    project_id = projects.create_project("owner-1", brief)

    assert projects.get_project("member-1", project_id)["brief"]["name"] == (
        "Shared project"
    )
    assert [project["project_id"] for project in projects.list_projects("member-1")] == [
        project_id
    ]
    with pytest.raises(WorkspacePermissionDenied, match="Only a workspace owner"):
        store.create_invitation("member-1", "another@example.com")

    assert store.remove_member("owner-1", "member-1") is True
    assert projects.get_project("member-1", project_id) is None
    assert database.data["users"]["member-1"]["profile"]["workspace_id"] == "member-1"


def test_expired_invitation_does_not_block_a_reinvite(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    database = MemoryDatabase()
    _patch_reference(monkeypatch, database)
    store = FirebaseWorkspaceStore(Settings())
    store.ensure_personal_workspace(
        "owner-1", _profile("owner-1", "owner@example.com", "Owner")
    )

    expired = store.create_invitation("owner-1", "member@example.com")
    database.data["workspaces"]["owner-1"]["invitations"][expired["invitation_id"]][
        "expires_at"
    ] = "2000-01-01T00:00:00+00:00"

    replacement = store.create_invitation("owner-1", "member@example.com")

    assert replacement["invitation_id"] != expired["invitation_id"]


def test_team_routes_use_authenticated_identity_and_verified_email() -> None:
    class RouteStore:
        def __init__(self) -> None:
            self.accepted: tuple[str, str, str, str] | None = None

        def get_team(self, uid: str) -> dict[str, Any]:
            return {"workspace_id": "workspace-1", "members": [], "invitations": []}

        def create_invitation(self, uid: str, email: str) -> dict[str, str]:
            assert uid == "owner-1"
            assert email == "member@example.com"
            return {
                "invitation_id": "invite-1",
                "token": "secret-token",
                "expires_at": "2026-12-25T00:00:00+00:00",
                "workspace_name": "Workspace",
            }

        def set_active_workspace(
            self, uid: str, workspace_id: str
        ) -> dict[str, str]:
            return {"workspace_id": workspace_id, "workspace_name": "Workspace"}

        def accept_invitation(
            self, uid: str, email: str, invitation_id: str, token: str
        ) -> dict[str, str]:
            self.accepted = (uid, email, invitation_id, token)
            return {"workspace_id": "workspace-1", "workspace_name": "Workspace"}

    store = RouteStore()
    app.dependency_overrides[get_current_uid] = lambda: "owner-1"
    app.dependency_overrides[get_current_claims] = lambda: {
        "uid": "member-1",
        "email": "member@example.com",
        "email_verified": True,
    }
    app.dependency_overrides[get_workspace_store] = lambda: store
    try:
        client = TestClient(app)
        team = client.get("/api/v1/team")
        created = client.post(
            "/api/v1/team/invitations",
            json={"email": " Member@Example.com "},
        )
        switched = client.put(
            "/api/v1/team/active-workspace",
            json={"workspace_id": "workspace-1"},
        )
        accepted = client.post(
            "/api/v1/team/invitations/invite-1/accept",
            json={"token": "secret-token-that-is-at-least-32-characters"},
        )
        invalid_email = client.post(
            "/api/v1/team/invitations",
            json={"email": "not-an-email"},
        )
    finally:
        app.dependency_overrides.clear()

    assert team.status_code == 200
    assert created.status_code == 201
    assert created.json()["token"] == "secret-token"
    assert switched.status_code == 200
    assert switched.json()["workspace_id"] == "workspace-1"
    assert accepted.status_code == 200
    assert store.accepted == (
        "member-1",
        "member@example.com",
        "invite-1",
        "secret-token-that-is-at-least-32-characters",
    )
    assert invalid_email.status_code == 422
