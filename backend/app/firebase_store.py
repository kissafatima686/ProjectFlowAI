from datetime import datetime, timedelta, timezone
import hashlib
import hmac
import secrets
from typing import Any

from .firebase import reference
from .quota import QuotaExceeded, advance_usage, local_quota_date
from .schemas import PlanPhase, ProjectBrief, RequirementCreate
from .settings import Settings
from .workspace_store import FirebaseWorkspaceStore


class ProjectReadOnlyError(PermissionError):
    pass


class ProjectInviteError(ValueError):
    pass


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def timestamp(value: datetime | None = None) -> str:
    return (value or utc_now()).isoformat()


class FirebaseProjectStore:
    def __init__(self, settings: Settings):
        self.settings = settings
        self.workspace_store = FirebaseWorkspaceStore(settings)

    def is_shared_member_only(self, uid: str) -> bool:
        shared_map = reference(f"/user_shared_projects/{uid}", self.settings).get()
        if not isinstance(shared_map, dict) or not shared_map:
            return False
        own_projects = reference(
            f"/workspaces/{uid}/projects", self.settings
        ).get()
        return not isinstance(own_projects, dict) or not own_projects

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        if self._find_writable_project_ref(uid, project_id) is None:
            return

    def create_project(self, uid: str, brief: ProjectBrief) -> str:
        if self.is_shared_member_only(uid):
            raise ProjectReadOnlyError(
                "Read-only access: only the Project Owner, Team Lead, or Manager can create projects or use AI."
            )
        workspace_id = self.workspace_store.active_workspace(uid)["workspace_id"]
        projects_ref = reference(f"/workspaces/{workspace_id}/projects", self.settings)
        project_ref = projects_ref.push()
        project_id = project_ref.key
        if not project_id:
            raise RuntimeError("Firebase did not create a project ID.")
        now = timestamp()
        project_ref.set(
            {
                "brief": brief.model_dump(mode="json"),
                "phases": {},
                "assumptions": [],
                "status": "generating",
                "created_at": now,
                "updated_at": now,
            }
        )
        return project_id

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        location = self._find_project_ref(uid, project_id)
        project_ref = location[1] if location is not None else None
        record = project_ref.get() if project_ref is not None else None
        if record is None:
            return None
        if not isinstance(record, dict):
            raise RuntimeError("Stored project data has an invalid shape.")
        return self._normalize_project(project_id, record, location[0])

    def list_projects(
        self, uid: str, limit: int | None = 50
    ) -> list[dict[str, Any]]:
        projects = []
        seen_ids: set[str] = set()
        for workspace_id in self.workspace_store.workspace_ids(uid):
            records = reference(
                f"/workspaces/{workspace_id}/projects", self.settings
            ).get() or {}
            if not isinstance(records, dict):
                raise RuntimeError("Stored project collection has an invalid shape.")
            for project_id, record in records.items():
                if isinstance(project_id, str) and isinstance(record, dict):
                    seen_ids.add(project_id)
                    projects.append(
                        self._normalize_project(
                            project_id, record, workspace_id, is_read_only=False
                        )
                    )
        shared_map = (
            reference(f"/user_shared_projects/{uid}", self.settings).get() or {}
        )
        if isinstance(shared_map, dict):
            for project_id, meta in shared_map.items():
                if (
                    not isinstance(project_id, str)
                    or project_id in seen_ids
                    or not isinstance(meta, dict)
                ):
                    continue
                shared_ws = meta.get("workspace_id")
                if not isinstance(shared_ws, str) or not shared_ws:
                    continue
                record = reference(
                    f"/workspaces/{shared_ws}/projects/{project_id}",
                    self.settings,
                ).get()
                if isinstance(record, dict):
                    seen_ids.add(project_id)
                    projects.append(
                        self._normalize_project(
                            project_id, record, shared_ws, is_read_only=True
                        )
                    )
        projects.sort(key=lambda project: project["updated_at"], reverse=True)
        return projects if limit is None else projects[:limit]

    def append_phase(
        self,
        uid: str,
        project_id: str,
        index: int,
        phase: PlanPhase,
    ) -> None:
        project_ref = self._require_project_ref(uid, project_id)
        project_ref.child(f"phases/{index}").set(phase.model_dump(mode="json"))
        project_ref.update({"updated_at": timestamp()})

    def complete_project(
        self,
        uid: str,
        project_id: str,
        phases: list[PlanPhase],
        assumptions: list[str],
    ) -> dict[str, Any]:
        project_ref = self._require_project_ref(uid, project_id)
        phase_map = {
            str(index): phase.model_dump(mode="json")
            for index, phase in enumerate(phases)
        }
        now = timestamp()
        project_ref.update(
            {
                "phases": phase_map,
                "assumptions": assumptions,
                "status": "complete",
                "updated_at": now,
                "completed_at": now,
                "last_error_code": None,
            }
        )
        project = self.get_project(uid, project_id)
        if project is None:
            raise RuntimeError("Completed project disappeared from Firebase.")
        return project

    def mark_incomplete(
        self, uid: str, project_id: str, error_code: str
    ) -> None:
        self._require_project_ref(uid, project_id).update(
            {
                "status": "incomplete",
                "updated_at": timestamp(),
                "last_error_code": error_code,
            }
        )

    def mark_generating(self, uid: str, project_id: str) -> None:
        self._require_project_ref(uid, project_id).update(
            {
                "status": "generating",
                "updated_at": timestamp(),
                "last_error_code": None,
            }
        )

    def delete_project(self, uid: str, project_id: str) -> None:
        location = self._find_project_ref(uid, project_id, allow_shared=False)
        if location is None:
            if self._find_project_ref(uid, project_id, allow_shared=True) is not None:
                raise ProjectReadOnlyError(
                    "Read-only access: only the project owner can delete this project."
                )
            return
        location[1].delete()

    def set_archived(
        self, uid: str, project_id: str, archived: bool
    ) -> dict[str, Any] | None:
        project = self.get_project(uid, project_id)
        if project is None:
            return None
        now = timestamp()
        self._require_project_ref(uid, project_id).update(
            {
                "archived_at": now if archived else None,
                "updated_at": now,
            }
        )
        return self.get_project(uid, project_id)

    def list_requirements(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        records = project_ref.child("requirements").get() or {}
        if not isinstance(records, dict):
            raise RuntimeError("Stored project requirements have an invalid shape.")
        requirements = [
            {"requirement_id": requirement_id, **record}
            for requirement_id, record in records.items()
            if isinstance(requirement_id, str) and isinstance(record, dict)
        ]
        requirements.sort(key=lambda item: item.get("created_at", ""), reverse=True)
        return requirements

    def create_requirements(
        self,
        uid: str,
        project_id: str,
        requirements: list[RequirementCreate],
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        requirements_ref = project_ref.child("requirements")
        now = timestamp()
        updates: dict[str, Any] = {}
        created: list[dict[str, Any]] = []
        for requirement in requirements:
            requirement_ref = requirements_ref.push()
            requirement_id = requirement_ref.key
            if not requirement_id:
                raise RuntimeError("Firebase did not create a requirement ID.")
            record = {
                **requirement.model_dump(mode="json"),
                "created_at": now,
                "updated_at": now,
            }
            updates[f"requirements/{requirement_id}"] = record
            created.append({"requirement_id": requirement_id, **record})
        if updates:
            updates["updated_at"] = now
            project_ref.update(updates)
        return created

    def update_requirement(
        self,
        uid: str,
        project_id: str,
        requirement_id: str,
        requirement: RequirementCreate,
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        requirement_ref = project_ref.child(f"requirements/{requirement_id}")
        current = requirement_ref.get()
        if not isinstance(current, dict):
            return None
        record = {
            **requirement.model_dump(mode="json"),
            "created_at": current.get("created_at", timestamp()),
            "updated_at": timestamp(),
        }
        project_ref.update(
            {
                f"requirements/{requirement_id}": record,
                "updated_at": record["updated_at"],
            }
        )
        return {"requirement_id": requirement_id, **record}

    def delete_requirement(
        self, uid: str, project_id: str, requirement_id: str
    ) -> bool:
        if self.get_project(uid, project_id) is None:
            return False
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return False
        project_ref = location[1]
        requirement_ref = project_ref.child(f"requirements/{requirement_id}")
        if requirement_ref.get() is None:
            return False
        project_ref.update(
            {
                f"requirements/{requirement_id}": None,
                "updated_at": timestamp(),
            }
        )
        return True

    def list_user_stories(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        records = project_ref.child("user_stories").get() or {}
        if not isinstance(records, dict):
            raise RuntimeError("Stored project user stories have an invalid shape.")
        stories = [
            {"story_id": story_id, **record}
            for story_id, record in records.items()
            if isinstance(story_id, str) and isinstance(record, dict)
        ]
        stories.sort(key=lambda item: item.get("created_at", ""), reverse=True)
        return stories

    def create_user_story(
        self, uid: str, project_id: str, story: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        story_ref = project_ref.child("user_stories").push()
        story_id = story_ref.key
        if not story_id:
            raise RuntimeError("Firebase did not create a user story ID.")
        now = timestamp()
        record = {
            **story.model_dump(mode="json"),
            "created_at": now,
            "updated_at": now,
        }
        project_ref.update(
            {
                f"user_stories/{story_id}": record,
                "updated_at": now,
            }
        )
        return {"story_id": story_id, **record}

    def update_user_story(
        self, uid: str, project_id: str, story_id: str, story: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        story_ref = project_ref.child(f"user_stories/{story_id}")
        current = story_ref.get()
        if not isinstance(current, dict):
            return None
        record = {
            **story.model_dump(mode="json"),
            "created_at": current.get("created_at", timestamp()),
            "updated_at": timestamp(),
        }
        project_ref.update(
            {
                f"user_stories/{story_id}": record,
                "updated_at": record["updated_at"],
            }
        )
        return {"story_id": story_id, **record}

    def delete_user_story(
        self, uid: str, project_id: str, story_id: str
    ) -> bool:
        if self.get_project(uid, project_id) is None:
            return False
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return False
        project_ref = location[1]
        story_ref = project_ref.child(f"user_stories/{story_id}")
        if story_ref.get() is None:
            return False
        project_ref.update(
            {
                f"user_stories/{story_id}": None,
                "updated_at": timestamp(),
            }
        )
        return True

    def list_tasks(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        records = project_ref.child("tasks").get() or {}
        if not isinstance(records, dict):
            raise RuntimeError("Stored project tasks have an invalid shape.")
        tasks = [
            {"task_id": task_id, **record}
            for task_id, record in records.items()
            if isinstance(task_id, str) and isinstance(record, dict)
        ]
        tasks.sort(key=lambda item: item.get("created_at", ""), reverse=True)
        return tasks

    def create_task(
        self, uid: str, project_id: str, task: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        task_ref = project_ref.child("tasks").push()
        task_id = task_ref.key
        if not task_id:
            raise RuntimeError("Firebase did not create a task ID.")
        now = timestamp()
        record = {
            **task.model_dump(mode="json"),
            "created_at": now,
            "updated_at": now,
        }
        project_ref.update(
            {
                f"tasks/{task_id}": record,
                "updated_at": now,
            }
        )
        return {"task_id": task_id, **record}

    def update_task(
        self, uid: str, project_id: str, task_id: str, task: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        task_ref = project_ref.child(f"tasks/{task_id}")
        current = task_ref.get()
        if not isinstance(current, dict):
            return None
        record = {
            **task.model_dump(mode="json"),
            "created_at": current.get("created_at", timestamp()),
            "updated_at": timestamp(),
        }
        project_ref.update(
            {
                f"tasks/{task_id}": record,
                "updated_at": record["updated_at"],
            }
        )
        return {"task_id": task_id, **record}

    def update_task_status(
        self, uid: str, project_id: str, task_id: str, new_status: str
    ) -> dict[str, Any] | None:
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        task_ref = project_ref.child(f"tasks/{task_id}")
        current = task_ref.get()
        if not isinstance(current, dict):
            return None
        now = timestamp()
        record = {
            **current,
            "status": new_status,
            "updated_at": now,
        }
        project_ref.update(
            {
                f"tasks/{task_id}": record,
                "updated_at": now,
            }
        )
        return {"task_id": task_id, **record}

    def add_task_contribution(
        self,
        uid: str,
        project_id: str,
        task_id: str,
        author_name: str,
        note: str,
    ) -> dict[str, Any] | None:
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        task_ref = project_ref.child(f"tasks/{task_id}")
        current = task_ref.get()
        if not isinstance(current, dict):
            return None
        now = timestamp()
        entry = {
            "uid": uid,
            "author": author_name,
            "note": note.strip(),
            "created_at": now,
        }
        existing_contribs = current.get("contributions")
        contributions = (
            list(existing_contribs) if isinstance(existing_contribs, list) else []
        )
        contributions.append(entry)
        prev_desc = str(current.get("description") or "").strip()
        stamp = now[:10]
        contribution_line = f"[{stamp} · {author_name}]: {note.strip()}"
        updated_desc = (
            f"{prev_desc}\n{contribution_line}" if prev_desc else contribution_line
        )
        record = {
            **current,
            "description": updated_desc,
            "contributions": contributions,
            "updated_at": now,
        }
        project_ref.update(
            {
                f"tasks/{task_id}": record,
                "updated_at": now,
            }
        )
        return {"task_id": task_id, **record}

    def list_project_shared_members(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        location = self._find_project_ref(uid, project_id, allow_shared=True)
        if location is None:
            return None
        workspace_id, project_ref = location
        members: list[dict[str, Any]] = []
        ws_members = (
            reference(f"/workspaces/{workspace_id}/members", self.settings).get()
            or {}
        )
        if isinstance(ws_members, dict):
            for mid, rec in ws_members.items():
                if isinstance(rec, dict) and rec.get("role") == "owner":
                    members.append(
                        {
                            "uid": str(mid),
                            "name": str(
                                rec.get("full_name")
                                or rec.get("email")
                                or "Project Owner"
                            ),
                            "email": str(rec.get("email") or ""),
                            "role": "Owner",
                            "joined_at": str(rec.get("joined_at") or ""),
                        }
                    )
        raw = project_ref.child("shared_members").get() or {}
        if isinstance(raw, dict):
            joined = [
                {
                    "uid": str(item.get("uid") or key),
                    "name": str(
                        item.get("name") or item.get("email") or "Team Member"
                    ),
                    "email": str(item.get("email") or ""),
                    "role": "Team Member",
                    "joined_at": str(item.get("joined_at") or ""),
                }
                for key, item in raw.items()
                if isinstance(item, dict)
            ]
            joined.sort(key=lambda m: m.get("joined_at", ""), reverse=True)
            members.extend(joined)
        return members

    def delete_task(self, uid: str, project_id: str, task_id: str) -> bool:
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return False
        project_ref = location[1]
        task_ref = project_ref.child(f"tasks/{task_id}")
        if task_ref.get() is None:
            return False
        project_ref.update(
            {
                f"tasks/{task_id}": None,
                "updated_at": timestamp(),
            }
        )
        return True

    def list_risks(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        records = project_ref.child("risks").get() or {}
        if not isinstance(records, dict):
            raise RuntimeError("Stored project risks have an invalid shape.")
        risks = [
            {"risk_id": risk_id, **record}
            for risk_id, record in records.items()
            if isinstance(risk_id, str) and isinstance(record, dict)
        ]
        risks.sort(key=lambda item: item.get("created_at", ""), reverse=True)
        return risks

    def create_risks(
        self, uid: str, project_id: str, risks: list[Any]
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        risks_ref = project_ref.child("risks")
        now = timestamp()
        updates: dict[str, Any] = {}
        created: list[dict[str, Any]] = []
        for risk in risks:
            risk_ref = risks_ref.push()
            risk_id = risk_ref.key
            if not risk_id:
                raise RuntimeError("Firebase did not create a risk ID.")
            record = {
                **risk.model_dump(mode="json"),
                "created_at": now,
                "updated_at": now,
            }
            updates[f"risks/{risk_id}"] = record
            created.append({"risk_id": risk_id, **record})
        if updates:
            updates["updated_at"] = now
            project_ref.update(updates)
        return created

    def update_risk(
        self, uid: str, project_id: str, risk_id: str, risk: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        risk_ref = project_ref.child(f"risks/{risk_id}")
        current = risk_ref.get()
        if not isinstance(current, dict):
            return None
        record = {
            **risk.model_dump(mode="json"),
            "created_at": current.get("created_at", timestamp()),
            "updated_at": timestamp(),
        }
        project_ref.update(
            {
                f"risks/{risk_id}": record,
                "updated_at": record["updated_at"],
            }
        )
        return {"risk_id": risk_id, **record}

    def delete_risk(self, uid: str, project_id: str, risk_id: str) -> bool:
        if self.get_project(uid, project_id) is None:
            return False
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return False
        project_ref = location[1]
        risk_ref = project_ref.child(f"risks/{risk_id}")
        if risk_ref.get() is None:
            return False
        project_ref.update(
            {
                f"risks/{risk_id}": None,
                "updated_at": timestamp(),
            }
        )
        return True

    def list_sprints(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        records = project_ref.child("sprints").get() or {}
        if not isinstance(records, dict):
            raise RuntimeError("Stored project sprints have an invalid shape.")
        sprints = []
        for sprint_id, record in records.items():
            if isinstance(sprint_id, str) and isinstance(record, dict):
                raw_tasks = record.get("task_ids")
                task_ids = raw_tasks if isinstance(raw_tasks, list) else []
                sprints.append(
                    {"sprint_id": sprint_id, **record, "task_ids": task_ids}
                )
        sprints.sort(key=lambda item: item.get("created_at", ""), reverse=True)
        return sprints

    def create_sprint(
        self, uid: str, project_id: str, sprint: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        sprint_ref = project_ref.child("sprints").push()
        sprint_id = sprint_ref.key
        if not sprint_id:
            raise RuntimeError("Firebase did not create a sprint ID.")
        now = timestamp()
        record = {
            **sprint.model_dump(mode="json"),
            "created_at": now,
            "updated_at": now,
        }
        project_ref.update(
            {
                f"sprints/{sprint_id}": record,
                "updated_at": now,
            }
        )
        return {"sprint_id": sprint_id, **record}

    def update_sprint(
        self, uid: str, project_id: str, sprint_id: str, sprint: Any
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        sprint_ref = project_ref.child(f"sprints/{sprint_id}")
        current = sprint_ref.get()
        if not isinstance(current, dict):
            return None
        record = {
            **sprint.model_dump(mode="json"),
            "created_at": current.get("created_at", timestamp()),
            "updated_at": timestamp(),
        }
        project_ref.update(
            {
                f"sprints/{sprint_id}": record,
                "updated_at": record["updated_at"],
            }
        )
        return {"sprint_id": sprint_id, **record}

    def update_sprint_status(
        self, uid: str, project_id: str, sprint_id: str, new_status: str
    ) -> dict[str, Any] | None:
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return None
        project_ref = location[1]
        sprint_ref = project_ref.child(f"sprints/{sprint_id}")
        current = sprint_ref.get()
        if not isinstance(current, dict):
            return None
        now = timestamp()
        raw_tasks = current.get("task_ids")
        record = {
            **current,
            "task_ids": raw_tasks if isinstance(raw_tasks, list) else [],
            "status": new_status,
            "updated_at": now,
        }
        project_ref.update(
            {
                f"sprints/{sprint_id}": record,
                "updated_at": now,
            }
        )
        return {"sprint_id": sprint_id, **record}

    def delete_sprint(self, uid: str, project_id: str, sprint_id: str) -> bool:
        if self.get_project(uid, project_id) is None:
            return False
        location = self._find_writable_project_ref(uid, project_id)
        if location is None:
            return False
        project_ref = location[1]
        sprint_ref = project_ref.child(f"sprints/{sprint_id}")
        if sprint_ref.get() is None:
            return False
        project_ref.update(
            {
                f"sprints/{sprint_id}": None,
                "updated_at": timestamp(),
            }
        )
        return True

    def reserve_generation(
        self,
        uid: str,
        *,
        limit: int,
        cooldown_seconds: int,
        now: datetime | None = None,
    ) -> None:
        current_time = now or utc_now()
        day = local_quota_date(current_time)
        usage_ref = reference(
            f"/users/{uid}/planner_usage/{day}", self.settings
        )
        rejected: list[QuotaExceeded] = []

        def update_usage(current: dict[str, int] | None) -> dict[str, int] | None:
            rejected.clear()
            try:
                return advance_usage(
                    current,
                    current_time,
                    limit=limit,
                    cooldown_seconds=cooldown_seconds,
                )
            except QuotaExceeded as error:
                rejected.append(error)
                return current

        usage_ref.transaction(update_usage)
        if rejected:
            raise rejected[0]

    def create_project_invite(
        self, uid: str, project_id: str
    ) -> dict[str, str]:
        location = self._find_project_ref(uid, project_id, allow_shared=False)
        if location is None:
            if self._find_project_ref(uid, project_id, allow_shared=True) is not None:
                raise ProjectReadOnlyError(
                    "Only the project owner can create invite links for this project."
                )
            raise ProjectInviteError("Project was not found.")
        workspace_id, project_ref = location
        record = project_ref.get()
        if not isinstance(record, dict):
            raise ProjectInviteError("Project was not found.")
        brief = record.get("brief") if isinstance(record.get("brief"), dict) else {}
        project_name = str(brief.get("name") or "Project")

        token = secrets.token_urlsafe(24)
        token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
        now = utc_now()
        expires_at = (now + timedelta(days=7)).isoformat()
        invite_ref = reference("/project_invites", self.settings).push()
        invite_id = invite_ref.key
        if not invite_id:
            raise RuntimeError("Could not allocate a project invite ID.")
        invite_ref.set(
            {
                "invite_id": invite_id,
                "project_id": project_id,
                "workspace_id": workspace_id,
                "project_name": project_name,
                "owner_uid": uid,
                "token_hash": token_hash,
                "role": "viewer",
                "used": False,
                "created_at": now.isoformat(),
                "expires_at": expires_at,
            }
        )
        return {
            "invite_id": invite_id,
            "token": token,
            "project_id": project_id,
            "project_name": project_name,
            "role": "viewer",
            "invite_link": f"projectflow://join-project?invite={invite_id}&token={token}",
            "expires_at": expires_at,
        }

    def accept_project_invite(
        self,
        uid: str,
        email: str,
        display_name: str,
        invite_id: str,
        token: str,
    ) -> dict[str, str]:
        invite_ref = reference(f"/project_invites/{invite_id}", self.settings)
        invite = invite_ref.get()
        if not isinstance(invite, dict):
            raise ProjectInviteError("Invite link is invalid or does not exist.")
        if invite.get("used") is True:
            raise ProjectInviteError(
                "This invite link has already been used and is now expired."
            )
        expires_raw = invite.get("expires_at")
        if isinstance(expires_raw, str):
            try:
                if utc_now() > datetime.fromisoformat(expires_raw):
                    raise ProjectInviteError("This invite link has expired.")
            except ValueError:
                pass
        expected_hash = str(invite.get("token_hash") or "")
        actual_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
        if not expected_hash or not hmac.compare_digest(expected_hash, actual_hash):
            raise ProjectInviteError("Invite link token is invalid.")

        project_id = str(invite.get("project_id") or "")
        workspace_id = str(invite.get("workspace_id") or "")
        project_name = str(invite.get("project_name") or "Project")
        owner_uid = str(invite.get("owner_uid") or "")
        if not project_id or not workspace_id:
            raise ProjectInviteError("Invite link is missing project information.")

        if uid == owner_uid or (
            self._find_project_ref(uid, project_id, allow_shared=False) is not None
        ):
            raise ProjectInviteError(
                "Project owner cannot join their own project as a team member."
            )

        now = timestamp()
        # Expire the one-time invite immediately upon first use
        invite_ref.update({"used": True, "used_by": uid, "used_at": now})
        reference(
            f"/user_shared_projects/{uid}/{project_id}", self.settings
        ).set(
            {
                "workspace_id": workspace_id,
                "project_id": project_id,
                "project_name": project_name,
                "role": "viewer",
                "joined_at": now,
            }
        )
        reference(
            f"/workspaces/{workspace_id}/projects/{project_id}/shared_members/{uid}",
            self.settings,
        ).set(
            {
                "uid": uid,
                "email": email,
                "name": display_name or email or "Team Member",
                "role": "viewer",
                "joined_at": now,
            }
        )
        return {
            "status": "joined",
            "project_id": project_id,
            "project_name": project_name,
            "role": "viewer",
        }

    def _find_project_ref(
        self, uid: str, project_id: str, *, allow_shared: bool = True
    ) -> tuple[str, Any] | None:
        for workspace_id in self.workspace_store.workspace_ids(uid):
            project_ref = reference(
                f"/workspaces/{workspace_id}/projects/{project_id}",
                self.settings,
            )
            if project_ref.get() is not None:
                return workspace_id, project_ref
        if allow_shared:
            shared = reference(
                f"/user_shared_projects/{uid}/{project_id}", self.settings
            ).get()
            if isinstance(shared, dict):
                shared_ws = shared.get("workspace_id")
                if isinstance(shared_ws, str) and shared_ws:
                    project_ref = reference(
                        f"/workspaces/{shared_ws}/projects/{project_id}",
                        self.settings,
                    )
                    if project_ref.get() is not None:
                        return shared_ws, project_ref
        return None

    def _find_writable_project_ref(
        self, uid: str, project_id: str
    ) -> tuple[str, Any] | None:
        location = self._find_project_ref(uid, project_id, allow_shared=False)
        if location is not None:
            return location
        if self._find_project_ref(uid, project_id, allow_shared=True) is not None:
            raise ProjectReadOnlyError(
                "Read-only access: only the Project Owner, Team Lead, or Manager can modify this project or use AI."
            )
        return None

    def _require_project_ref(self, uid: str, project_id: str) -> Any:
        location = self._find_project_ref(uid, project_id, allow_shared=False)
        if location is None:
            if self._find_project_ref(uid, project_id, allow_shared=True) is not None:
                raise ProjectReadOnlyError(
                    "Read-only access: only the project owner can edit this project."
                )
            raise RuntimeError("Project was not found in an accessible workspace.")
        return location[1]

    @staticmethod
    def _normalize_project(
        project_id: str,
        record: dict[str, Any],
        workspace_id: str,
        *,
        is_read_only: bool = False,
    ) -> dict[str, Any]:
        raw_phases = record.get("phases") or {}
        if isinstance(raw_phases, list):
            phases = raw_phases
        elif isinstance(raw_phases, dict):
            phases = [
                raw_phases[key]
                for key in sorted(raw_phases, key=lambda item: int(item))
            ]
        else:
            raise RuntimeError("Stored project phases have an invalid shape.")
        return {
            **record,
            "project_id": project_id,
            "workspace_id": workspace_id,
            "phases": phases,
            "is_read_only": is_read_only,
        }
