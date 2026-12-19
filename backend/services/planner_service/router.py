import asyncio
import logging
from collections.abc import AsyncIterator
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import StreamingResponse
from firebase_admin import exceptions as firebase_exceptions

from app.auth import get_current_uid
from app.firebase_store import FirebaseProjectStore
from app.planner_service import (
    PlannerService,
    ProjectNotFound,
    ProjectNotResumable,
)
from app.quota import QuotaExceeded
from app.schemas import (
    DashboardOverview,
    DashboardProject,
    ProjectAnalytics,
    ProjectArchiveUpdate,
    ProjectBrief,
    SprintAnalyticsSummary,
    WorkloadEntry,
)
from app.workspace_store import WorkspaceNotFound
from shared.dependencies import (
    get_planner_service,
    get_project_store,
    validate_project_id,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1", tags=["Planner, Dashboard & Analytics Service"])


def _stream(events: AsyncIterator[str]) -> StreamingResponse:
    return StreamingResponse(
        events,
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache, no-transform",
            "X-Accel-Buffering": "no",
        },
    )


@router.post("/planner/generations", status_code=status.HTTP_200_OK)
async def generate_plan(
    brief: ProjectBrief,
    uid: Annotated[str, Depends(get_current_uid)],
    service: Annotated[PlannerService, Depends(get_planner_service)],
) -> StreamingResponse:
    try:
        generation = await service.begin(uid, brief)
    except QuotaExceeded as error:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(error),
            headers={"Retry-After": str(error.retry_after_seconds)},
        ) from error
    except WorkspaceNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not start planner generation.")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save the project before generation. Please retry.",
        ) from error

    return _stream(service.events(generation))


@router.post("/planner/projects/{project_id}/resume")
async def resume_plan(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    service: Annotated[PlannerService, Depends(get_planner_service)],
) -> StreamingResponse:
    try:
        generation = await service.resume(uid, project_id)
    except ProjectNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Project was not found.",
        ) from error
    except ProjectNotResumable as error:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Only incomplete projects can be resumed.",
        ) from error
    except QuotaExceeded as error:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(error),
            headers={"Retry-After": str(error.retry_after_seconds)},
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not resume planner generation.")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not resume this project right now. Please retry.",
        ) from error

    return _stream(service.events(generation))


@router.get("/planner/projects")
async def list_projects(
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    limit: Annotated[int, Query(ge=1, le=50)] = 50,
) -> list[dict[str, Any]]:
    try:
        return await asyncio.to_thread(store.list_projects, uid, limit)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not list planner projects.")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load projects right now.",
        ) from error


@router.get("/dashboard/overview", response_model=DashboardOverview)
async def get_dashboard_overview(
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> DashboardOverview:
    try:
        projects = await asyncio.to_thread(store.list_projects, uid, None)
        summaries = [
            DashboardProject(
                project_id=project["project_id"],
                name=project["brief"]["name"],
                status=project["status"],
                updated_at=project["updated_at"],
                completed_phases=len(project["phases"]),
                archived=project.get("archived_at") is not None,
            )
            for project in projects
        ]
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load dashboard overview.")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load your dashboard right now.",
        ) from error
    active_count = sum(
        not project.archived and project.status != "complete"
        for project in summaries
    )
    completed_count = sum(
        not project.archived and project.status == "complete"
        for project in summaries
    )
    archived_count = sum(project.archived for project in summaries)
    return DashboardOverview(
        total_projects=len(summaries),
        active_projects=active_count,
        completed_projects=completed_count,
        archived_projects=archived_count,
        recent_projects=summaries[:5],
    )


@router.get("/planner/projects/{project_id}")
async def get_project(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    try:
        project = await asyncio.to_thread(store.get_project, uid, project_id)
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return project
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load planner project.")
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load this project right now.",
        ) from error


@router.patch("/planner/projects/{project_id}/archive")
async def set_project_archived(
    project_id: str,
    update: ProjectArchiveUpdate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    try:
        project = await asyncio.to_thread(
            store.set_archived,
            uid,
            project_id,
            update.archived,
        )
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return project
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update archive state for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this project right now.",
        ) from error


@router.delete("/planner/projects/{project_id}")
async def delete_project(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, str]:
    validate_project_id(project_id)
    try:
        project = await asyncio.to_thread(store.get_project, uid, project_id)
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        await asyncio.to_thread(store.delete_project, uid, project_id)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not delete planner project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not delete this project right now.",
        ) from error
    return {"status": "deleted", "project_id": project_id}


@router.get(
    "/planner/projects/{project_id}/analytics",
    response_model=ProjectAnalytics,
)
async def get_project_analytics(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> ProjectAnalytics:
    validate_project_id(project_id)
    try:
        project = await asyncio.to_thread(store.get_project, uid, project_id)
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        tasks = await asyncio.to_thread(store.list_tasks, uid, project_id) or []
        sprints = await asyncio.to_thread(store.list_sprints, uid, project_id) or []
        risks = await asyncio.to_thread(store.list_risks, uid, project_id) or []
        requirements = (
            await asyncio.to_thread(store.list_requirements, uid, project_id) or []
        )
        stories = (
            await asyncio.to_thread(store.list_user_stories, uid, project_id) or []
        )
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load analytics for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load project analytics right now.",
        ) from error

    total_tasks = len(tasks)
    completed_tasks = sum(1 for task in tasks if task.get("status") == "Completed")
    completion_percent = (
        round((completed_tasks / total_tasks) * 100) if total_tasks > 0 else 0
    )
    total_story_points = sum(int(task.get("story_points", 0) or 0) for task in tasks)
    completed_story_points = sum(
        int(task.get("story_points", 0) or 0)
        for task in tasks
        if task.get("status") == "Completed"
    )

    task_by_id = {
        task["task_id"]: task
        for task in tasks
        if isinstance(task.get("task_id"), str)
    }
    sprint_summaries: list[SprintAnalyticsSummary] = []
    for sprint in reversed(sprints):
        raw_ids = sprint.get("task_ids")
        task_ids = raw_ids if isinstance(raw_ids, list) else []
        sprint_tasks = [task_by_id[tid] for tid in task_ids if tid in task_by_id]
        planned_pts = sum(int(t.get("story_points", 0) or 0) for t in sprint_tasks)
        completed_pts = sum(
            int(t.get("story_points", 0) or 0)
            for t in sprint_tasks
            if t.get("status") == "Completed"
        )
        sprint_summaries.append(
            SprintAnalyticsSummary(
                sprint_id=str(sprint.get("sprint_id", "")),
                name=str(sprint.get("name", "Sprint")),
                status=str(sprint.get("status", "Planned")),
                planned_points=planned_pts,
                completed_points=completed_pts,
                capacity_points=int(sprint.get("capacity_points", 0) or 0),
            )
        )

    avg_velocity = (
        round(
            sum(item.completed_points for item in sprint_summaries)
            / len(sprint_summaries)
        )
        if sprint_summaries
        else completed_story_points
    )

    open_risks = sum(1 for risk in risks if risk.get("status") != "Resolved")
    critical_risks = sum(
        1
        for risk in risks
        if risk.get("status") != "Resolved" and risk.get("severity") == "Critical"
    )
    high_risks = sum(
        1
        for risk in risks
        if risk.get("status") != "Resolved" and risk.get("severity") == "High"
    )

    health_score = max(
        0,
        min(
            100,
            60
            + round(completion_percent * 0.4)
            - (critical_risks * 15)
            - (high_risks * 6),
        ),
    )
    health_label = (
        "Excellent"
        if health_score >= 80
        else "Good"
        if health_score >= 60
        else "Needs attention"
    )

    points_by_assignee: dict[str, int] = {}
    for task in tasks:
        assignee = str(task.get("assignee") or "").strip() or "Unassigned"
        points_by_assignee[assignee] = points_by_assignee.get(assignee, 0) + int(
            task.get("story_points", 0) or 0
        )
    workload: list[WorkloadEntry] = []
    for label, points in sorted(
        points_by_assignee.items(), key=lambda item: item[1], reverse=True
    ):
        percent = (
            round((points / total_story_points) * 100)
            if total_story_points > 0
            else 0
        )
        workload.append(WorkloadEntry(label=label, points=points, percent=percent))

    if critical_risks > 0:
        insight_title = "Mitigate critical risks before scaling scope"
        insight_summary = (
            f"This project has {critical_risks} open critical risk(s). "
            "Prioritize mitigation tasks in the current sprint to protect delivery."
        )
        insight_badge = "Risk alert"
    elif total_tasks == 0:
        insight_title = "Add tasks to unlock velocity tracking"
        insight_summary = (
            "Create tasks on the Task Management board and commit them in Sprint Planning "
            "to track completion trends and team workload."
        )
        insight_badge = "Getting started"
    else:
        insight_title = "Steady delivery momentum"
        insight_summary = (
            f"{completed_tasks} of {total_tasks} tasks ({completion_percent}%) are complete "
            f"across {len(sprints)} sprint(s) with an average velocity of {avg_velocity} points."
        )
        insight_badge = "Healthy capacity"

    brief = project.get("brief") if isinstance(project.get("brief"), dict) else {}
    return ProjectAnalytics(
        project_id=project_id,
        project_name=str(brief.get("name", "Project")),
        completion_percent=completion_percent,
        completed_tasks=completed_tasks,
        total_tasks=total_tasks,
        completed_story_points=completed_story_points,
        total_story_points=total_story_points,
        avg_velocity=avg_velocity,
        health_score=health_score,
        health_label=health_label,
        open_risks=open_risks,
        critical_risks=critical_risks,
        total_requirements=len(requirements),
        total_user_stories=len(stories),
        total_sprints=len(sprints),
        sprint_summaries=sprint_summaries,
        workload=workload,
        insight_title=insight_title,
        insight_summary=insight_summary,
        insight_badge=insight_badge,
    )
