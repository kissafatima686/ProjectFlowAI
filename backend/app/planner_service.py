import asyncio
import json
import logging
from collections.abc import AsyncIterator
from dataclasses import dataclass
from datetime import datetime, timezone
from typing import Any, Protocol

from pydantic import ValidationError

from .quota import QuotaExceeded
from .schemas import (
    CompletedProjectPlan,
    GeneratedPlanContent,
    PlanPhase,
    ProjectBrief,
)
from .stream_parser import PhaseStreamParser


logger = logging.getLogger(__name__)


class ProjectStore(Protocol):
    def create_project(self, uid: str, brief: ProjectBrief) -> str: ...

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None: ...

    def append_phase(
        self, uid: str, project_id: str, index: int, phase: PlanPhase
    ) -> None: ...

    def complete_project(
        self,
        uid: str,
        project_id: str,
        phases: list[PlanPhase],
        assumptions: list[str],
    ) -> dict[str, Any]: ...

    def mark_incomplete(
        self, uid: str, project_id: str, error_code: str
    ) -> None: ...

    def mark_generating(self, uid: str, project_id: str) -> None: ...

    def delete_project(self, uid: str, project_id: str) -> None: ...

    def reserve_generation(
        self, uid: str, *, limit: int, cooldown_seconds: int
    ) -> None: ...

    def list_projects(self, uid: str, limit: int = 50) -> list[dict[str, Any]]: ...


class PlanGenerator(Protocol):
    def stream(
        self, brief: ProjectBrief, existing_phases: list[PlanPhase]
    ) -> AsyncIterator[str]: ...


class ProjectNotFound(Exception):
    pass


class ProjectNotResumable(Exception):
    pass


@dataclass(frozen=True)
class Generation:
    uid: str
    project_id: str
    brief: ProjectBrief
    existing_phases: list[PlanPhase]
    created_at: str
    is_resume: bool


class PlannerService:
    def __init__(
        self,
        store: ProjectStore,
        generator: PlanGenerator,
        *,
        daily_limit: int = 5,
        cooldown_seconds: int = 10,
    ):
        self.store = store
        self.generator = generator
        self.daily_limit = daily_limit
        self.cooldown_seconds = cooldown_seconds

    async def begin(self, uid: str, brief: ProjectBrief) -> Generation:
        project_id = await asyncio.to_thread(self.store.create_project, uid, brief)
        try:
            await asyncio.to_thread(
                self.store.reserve_generation,
                uid,
                limit=self.daily_limit,
                cooldown_seconds=self.cooldown_seconds,
            )
        except QuotaExceeded:
            await asyncio.to_thread(self.store.delete_project, uid, project_id)
            raise

        project = await asyncio.to_thread(self.store.get_project, uid, project_id)
        if project is None:
            raise RuntimeError("New project could not be read from Firebase.")
        return Generation(
            uid=uid,
            project_id=project_id,
            brief=brief,
            existing_phases=[],
            created_at=project["created_at"],
            is_resume=False,
        )

    async def resume(self, uid: str, project_id: str) -> Generation:
        if not project_id or any(character in project_id for character in ".#$[]/"):
            raise ProjectNotFound
        project = await asyncio.to_thread(self.store.get_project, uid, project_id)
        if project is None:
            raise ProjectNotFound
        if project.get("status") != "incomplete":
            raise ProjectNotResumable

        brief = ProjectBrief.model_validate(project.get("brief"))
        phases = [
            PlanPhase.model_validate(phase) for phase in project.get("phases", [])
        ]
        if len(phases) > 4:
            raise RuntimeError("Stored project has too many completed phases.")

        await asyncio.to_thread(
            self.store.reserve_generation,
            uid,
            limit=self.daily_limit,
            cooldown_seconds=self.cooldown_seconds,
        )
        await asyncio.to_thread(self.store.mark_generating, uid, project_id)
        return Generation(
            uid=uid,
            project_id=project_id,
            brief=brief,
            existing_phases=phases,
            created_at=project["created_at"],
            is_resume=True,
        )

    async def get_project(self, uid: str, project_id: str) -> dict[str, Any]:
        if not project_id or any(character in project_id for character in ".#$[]/"):
            raise ProjectNotFound
        project = await asyncio.to_thread(self.store.get_project, uid, project_id)
        if project is None:
            raise ProjectNotFound
        return project

    async def list_projects(
        self, uid: str, *, limit: int = 50
    ) -> list[dict[str, Any]]:
        return await asyncio.to_thread(self.store.list_projects, uid, limit)

    async def events(self, generation: Generation) -> AsyncIterator[str]:
        uid = generation.uid
        project_id = generation.project_id
        existing_phases = list(generation.existing_phases)
        new_phases: list[PlanPhase] = []
        is_complete = False

        parser = PhaseStreamParser()
        output = ""
        try:
            yield _event(
                "project",
                {
                    "project_id": project_id,
                    "status": "generating",
                    "existing_phase_count": len(existing_phases),
                },
            )
            if generation.is_resume:
                for index, phase in enumerate(existing_phases):
                    yield _event(
                        "phase",
                        {
                            "project_id": project_id,
                            "index": index,
                            "total_phases": 4,
                            "phase": phase.model_dump(mode="json"),
                            "persisted": True,
                        },
                    )

            async for chunk in self.generator.stream(
                generation.brief, existing_phases
            ):
                output += chunk
                for phase in parser.feed(chunk):
                    index = len(existing_phases) + len(new_phases)
                    if index >= 4:
                        raise ValueError("Gemini returned too many project phases.")
                    await asyncio.to_thread(
                        self.store.append_phase,
                        uid,
                        project_id,
                        index,
                        phase,
                    )
                    new_phases.append(phase)
                    yield _event(
                        "phase",
                        {
                            "project_id": project_id,
                            "index": index,
                            "total_phases": 4,
                            "phase": phase.model_dump(mode="json"),
                            "persisted": True,
                        },
                    )

            content = GeneratedPlanContent.model_validate_json(output)
            expected_new_phases = 4 - len(existing_phases)
            if len(content.phases) != expected_new_phases:
                raise ValueError("Gemini returned an incomplete set of phases.")
            if content.phases != new_phases:
                raise ValueError("Gemini's final plan did not match streamed phases.")

            phases = existing_phases + content.phases
            completed = CompletedProjectPlan(
                project_id=project_id,
                brief=generation.brief,
                phases=phases,
                assumptions=content.assumptions,
                status="complete",
                created_at=generation.created_at,
                updated_at=utc_timestamp(),
            )
            saved_project = await asyncio.to_thread(
                self.store.complete_project,
                uid,
                project_id,
                phases,
                content.assumptions,
            )
            completed = completed.model_copy(
                update={"updated_at": saved_project["updated_at"]}
            )
            is_complete = True
            yield _event("completed", completed.model_dump(mode="json"))
        except (asyncio.CancelledError, GeneratorExit):
            if not is_complete:
                await self._mark_incomplete(uid, project_id, "client_disconnected")
            raise
        except (ValidationError, json.JSONDecodeError, ValueError) as error:
            logger.warning(
                "Planner output validation failed for project %s: %s",
                project_id,
                error,
            )
            await self._mark_incomplete(uid, project_id, "invalid_model_output")
            yield _event(
                "error",
                {
                    "project_id": project_id,
                    "status": "incomplete",
                    "message": "The generated plan was incomplete or invalid. You can resume it.",
                },
            )
        except Exception:
            logger.exception("Planner generation failed for project %s.", project_id)
            await self._mark_incomplete(uid, project_id, "generation_failed")
            yield _event(
                "error",
                {
                    "project_id": project_id,
                    "status": "incomplete",
                    "message": "Plan generation stopped. Saved phases are available to resume.",
                },
            )

    async def _mark_incomplete(
        self, uid: str, project_id: str, error_code: str
    ) -> None:
        try:
            await asyncio.to_thread(
                self.store.mark_incomplete, uid, project_id, error_code
            )
        except Exception:
            logger.exception(
                "Could not mark project %s incomplete after generation stopped.",
                project_id,
            )


def _event(name: str, data: dict[str, Any]) -> str:
    return (
        f"event: {name}\n"
        f"data: {json.dumps(data, ensure_ascii=False, separators=(',', ':'))}\n\n"
    )


def utc_timestamp() -> str:
    return datetime.now(timezone.utc).isoformat()
