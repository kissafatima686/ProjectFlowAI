import json
from collections.abc import AsyncIterator
from typing import Any

import pytest

from app.planner_service import Generation, PlannerService
from app.schemas import PlanPhase, ProjectBrief


def make_brief() -> ProjectBrief:
    return ProjectBrief.model_validate(
        {
            "name": "Inventory planner",
            "description": "Help teams manage inventory.",
            "project_type": "Software development",
            "estimated_duration": "3–6 months",
            "team_size": "6–10 people",
            "delivery_approach": "Agile / Scrum",
            "objectives": "Reduce stock-outs.",
            "technologies": ["Flutter"],
        }
    )


def phase(index: int) -> dict[str, Any]:
    return {
        "title": f"Phase {index}",
        "outcome": f"Outcome {index}",
        "tasks": [f"Task {index}.1", f"Task {index}.2"],
    }


class FakeStore:
    def __init__(self) -> None:
        self.phases: dict[int, PlanPhase] = {}
        self.status = "generating"
        self.assumptions: list[str] = []

    def append_phase(
        self, uid: str, project_id: str, index: int, value: PlanPhase
    ) -> None:
        self.phases[index] = value

    def complete_project(
        self,
        uid: str,
        project_id: str,
        phases: list[PlanPhase],
        assumptions: list[str],
    ) -> dict[str, Any]:
        self.status = "complete"
        self.assumptions = assumptions
        return {"updated_at": "2026-12-17T00:01:00+00:00"}

    def mark_incomplete(
        self, uid: str, project_id: str, error_code: str
    ) -> None:
        self.status = "incomplete"


class ChunkGenerator:
    def __init__(self, chunks: list[str], failure: Exception | None = None):
        self.chunks = chunks
        self.failure = failure

    async def stream(
        self, brief: ProjectBrief, existing_phases: list[PlanPhase]
    ) -> AsyncIterator[str]:
        for chunk in self.chunks:
            yield chunk
        if self.failure is not None:
            raise self.failure


def generation() -> Generation:
    return Generation(
        uid="owner-1",
        project_id="project-1",
        brief=make_brief(),
        existing_phases=[],
        created_at="2026-12-17T00:00:00+00:00",
        is_resume=False,
    )


def full_output() -> str:
    return json.dumps(
        {
            "phases": [phase(index) for index in range(1, 5)],
            "assumptions": ["Dates are planning estimates."],
        }
    )


@pytest.mark.asyncio
async def test_generation_persists_phases_and_completes() -> None:
    store = FakeStore()
    result = await _collect(
        PlannerService(store, ChunkGenerator([full_output()])).events(generation())
    )

    assert [event for event, _ in result].count("phase") == 4
    assert result[-1][0] == "completed"
    assert store.status == "complete"
    assert len(store.phases) == 4


@pytest.mark.asyncio
async def test_failed_stream_keeps_completed_phase_and_marks_incomplete() -> None:
    store = FakeStore()
    partial = json.dumps({"phases": [phase(1)]})[:-1]
    events = await _collect(
        PlannerService(
            store,
            ChunkGenerator([partial], failure=RuntimeError("provider unavailable")),
        ).events(generation())
    )

    assert [event for event, _ in events].count("phase") == 1
    assert events[-1][0] == "error"
    assert store.status == "incomplete"
    assert list(store.phases) == [0]


async def _collect(events: AsyncIterator[str]) -> list[tuple[str, dict[str, Any]]]:
    collected = []
    async for event in events:
        header, data = event.strip().split("\ndata: ", maxsplit=1)
        name = header.removeprefix("event: ")
        collected.append((name, json.loads(data)))
    return collected
