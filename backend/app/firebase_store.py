from datetime import datetime, timezone
from typing import Any

from .firebase import reference
from .quota import QuotaExceeded, advance_usage, local_quota_date
from .schemas import PlanPhase, ProjectBrief, RequirementCreate
from .settings import Settings
from .workspace_store import FirebaseWorkspaceStore


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def timestamp(value: datetime | None = None) -> str:
    return (value or utc_now()).isoformat()


class FirebaseProjectStore:
    def __init__(self, settings: Settings):
        self.settings = settings
        self.workspace_store = FirebaseWorkspaceStore(settings)

    def create_project(self, uid: str, brief: ProjectBrief) -> str:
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
        for workspace_id in self.workspace_store.workspace_ids(uid):
            records = reference(
                f"/workspaces/{workspace_id}/projects", self.settings
            ).get() or {}
            if not isinstance(records, dict):
                raise RuntimeError("Stored project collection has an invalid shape.")
            projects.extend(
                self._normalize_project(project_id, record, workspace_id)
                for project_id, record in records.items()
                if isinstance(project_id, str) and isinstance(record, dict)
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
        location = self._find_project_ref(uid, project_id)
        if location is not None:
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        if self.get_project(uid, project_id) is None:
            return None
        location = self._find_project_ref(uid, project_id)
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

    def delete_task(self, uid: str, project_id: str, task_id: str) -> bool:
        if self.get_project(uid, project_id) is None:
            return False
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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
        location = self._find_project_ref(uid, project_id)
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

    def _find_project_ref(
        self, uid: str, project_id: str
    ) -> tuple[str, Any] | None:
        for workspace_id in self.workspace_store.workspace_ids(uid):
            project_ref = reference(
                f"/workspaces/{workspace_id}/projects/{project_id}",
                self.settings,
            )
            if project_ref.get() is not None:
                return workspace_id, project_ref
        return None

    def _require_project_ref(self, uid: str, project_id: str) -> Any:
        location = self._find_project_ref(uid, project_id)
        if location is None:
            raise RuntimeError("Project was not found in an accessible workspace.")
        return location[1]

    @staticmethod
    def _normalize_project(
        project_id: str, record: dict[str, Any], workspace_id: str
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
        }
