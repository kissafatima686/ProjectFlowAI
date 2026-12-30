import asyncio
import logging
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import exceptions as firebase_exceptions
from pydantic import BaseModel, Field

from app.auth import get_current_claims, get_current_uid
from app.firebase_store import FirebaseProjectStore, ProjectReadOnlyError
from app.gemini_requirements import GeminiRequirementGenerator
from app.gemini_user_stories import GeminiUserStoryGenerator
from app.quota import QuotaExceeded
from app.schemas import (
    GeneratedRequirementTasks,
    GeneratedRequirements,
    ProjectBrief,
    RequirementBatchCreate,
    RequirementCreate,
    SprintCreate,
    SprintStatusUpdate,
    TaskCreate,
    TaskStatusUpdate,
    UserStoryCreate,
    UserStoryDraft,
    UserStoryGenerateRequest,
)
from app.settings import Settings, get_settings
from shared.dependencies import (
    get_project_store,
    get_requirement_generator,
    get_user_story_generator,
    validate_firebase_key,
    validate_project_id,
)

logger = logging.getLogger(__name__)
router = APIRouter(
    prefix="/api/v1",
    tags=["Delivery Service (Requirements, Stories, Tasks, Sprints)"],
)


# --- Requirements ---


@router.get("/planner/projects/{project_id}/requirements")
async def list_requirements(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        requirements = await asyncio.to_thread(
            store.list_requirements, uid, project_id
        )
        if requirements is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return requirements
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not list requirements for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load requirements right now.",
        ) from error


@router.post("/planner/projects/{project_id}/requirements/bulk")
async def create_requirements(
    project_id: str,
    request: RequirementBatchCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        requirements = await asyncio.to_thread(
            store.create_requirements,
            uid,
            project_id,
            request.requirements,
        )
        if requirements is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return requirements
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not save requirements for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save these requirements right now.",
        ) from error


@router.post("/planner/projects/{project_id}/requirements/generate")
async def generate_requirements(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    generator: Annotated[
        GeminiRequirementGenerator, Depends(get_requirement_generator)
    ],
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeneratedRequirements:
    validate_project_id(project_id)
    try:
        project = await asyncio.to_thread(store.get_project, uid, project_id)
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        await asyncio.to_thread(store.require_owner_or_manager, uid, project_id)
        await asyncio.to_thread(
            store.reserve_generation,
            uid,
            limit=settings.rate_limit_per_day,
            cooldown_seconds=settings.rate_limit_cooldown_seconds,
        )
        brief = ProjectBrief.model_validate(project.get("brief"))
        return await generator.generate(brief)
    except ProjectReadOnlyError:
        raise
    except QuotaExceeded as error:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(error),
            headers={"Retry-After": str(error.retry_after_seconds)},
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not generate requirements for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not generate requirements right now.",
        ) from error
    except HTTPException:
        raise
    except Exception as error:
        logger.exception("AI requirement generation failed for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI could not create valid requirements. Please retry.",
        ) from error


@router.post(
    "/planner/projects/{project_id}/requirements/{requirement_id}/generate-tasks"
)
async def generate_tasks_from_requirement(
    project_id: str,
    requirement_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    generator: Annotated[
        GeminiRequirementGenerator, Depends(get_requirement_generator)
    ],
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeneratedRequirementTasks:
    validate_project_id(project_id)
    validate_project_id(requirement_id)
    try:
        project = await asyncio.to_thread(store.get_project, uid, project_id)
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        await asyncio.to_thread(store.require_owner_or_manager, uid, project_id)
        requirements = await asyncio.to_thread(
            store.list_requirements, uid, project_id
        )
        target = next(
            (
                item
                for item in (requirements or [])
                if item.get("requirement_id") == requirement_id
            ),
            None,
        )
        if target is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Requirement was not found.",
            )
        await asyncio.to_thread(
            store.reserve_generation,
            uid,
            limit=settings.rate_limit_per_day,
            cooldown_seconds=settings.rate_limit_cooldown_seconds,
        )
        brief = ProjectBrief.model_validate(project.get("brief"))
        return await generator.generate_tasks_for_requirement(brief, target)
    except ProjectReadOnlyError:
        raise
    except QuotaExceeded as error:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(error),
            headers={"Retry-After": str(error.retry_after_seconds)},
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception(
            "Could not generate tasks for requirement %s.", requirement_id
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not generate tasks right now.",
        ) from error
    except HTTPException:
        raise
    except Exception as error:
        logger.exception(
            "AI requirement-to-tasks generation failed for %s.", requirement_id
        )
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI could not convert this requirement into tasks. Please retry.",
        ) from error


@router.put("/planner/projects/{project_id}/requirements/{requirement_id}")
async def update_requirement(
    project_id: str,
    requirement_id: str,
    requirement: RequirementCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_project_id(requirement_id)
    try:
        saved = await asyncio.to_thread(
            store.update_requirement,
            uid,
            project_id,
            requirement_id,
            requirement,
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Requirement was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update requirement %s.", requirement_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this requirement right now.",
        ) from error


@router.delete("/planner/projects/{project_id}/requirements/{requirement_id}")
async def delete_requirement(
    project_id: str,
    requirement_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, str]:
    validate_project_id(project_id)
    validate_project_id(requirement_id)
    try:
        deleted = await asyncio.to_thread(
            store.delete_requirement, uid, project_id, requirement_id
        )
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Requirement was not found.",
            )
        return {"status": "deleted", "requirement_id": requirement_id}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not delete requirement %s.", requirement_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not delete this requirement right now.",
        ) from error


# --- User Stories ---


@router.get("/planner/projects/{project_id}/user-stories")
async def list_user_stories(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        stories = await asyncio.to_thread(store.list_user_stories, uid, project_id)
        if stories is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return stories
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not list user stories for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load user stories right now.",
        ) from error


@router.post("/planner/projects/{project_id}/user-stories/generate")
async def generate_user_story(
    project_id: str,
    request: UserStoryGenerateRequest,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    generator: Annotated[
        GeminiUserStoryGenerator, Depends(get_user_story_generator)
    ],
    settings: Annotated[Settings, Depends(get_settings)],
) -> UserStoryDraft:
    validate_project_id(project_id)
    if request.requirement_id is not None:
        validate_firebase_key(request.requirement_id)
    try:
        project = await asyncio.to_thread(store.get_project, uid, project_id)
        if project is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        await asyncio.to_thread(store.require_owner_or_manager, uid, project_id)
        linked_requirement: dict[str, Any] | None = None
        if request.requirement_id is not None:
            requirements = await asyncio.to_thread(
                store.list_requirements, uid, project_id
            )
            linked_requirement = next(
                (
                    item
                    for item in (requirements or [])
                    if item.get("requirement_id") == request.requirement_id
                ),
                None,
            )
        await asyncio.to_thread(
            store.reserve_generation,
            uid,
            limit=settings.rate_limit_per_day,
            cooldown_seconds=settings.rate_limit_cooldown_seconds,
        )
        brief = ProjectBrief.model_validate(project.get("brief"))
        return await generator.generate(
            brief, request, linked_requirement=linked_requirement
        )
    except ProjectReadOnlyError:
        raise
    except QuotaExceeded as error:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(error),
            headers={"Retry-After": str(error.retry_after_seconds)},
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not generate user story for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not generate a user story right now.",
        ) from error
    except HTTPException:
        raise
    except Exception as error:
        logger.exception("AI user story generation failed for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI could not create a valid user story. Please retry.",
        ) from error


@router.post(
    "/planner/projects/{project_id}/user-stories",
    status_code=status.HTTP_201_CREATED,
)
async def create_user_story(
    project_id: str,
    story: UserStoryCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    if story.requirement_id is not None:
        validate_firebase_key(story.requirement_id)
    try:
        saved = await asyncio.to_thread(
            store.create_user_story, uid, project_id, story
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not save user story for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save this user story right now.",
        ) from error


@router.put("/planner/projects/{project_id}/user-stories/{story_id}")
async def update_user_story(
    project_id: str,
    story_id: str,
    story: UserStoryCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_firebase_key(story_id)
    if story.requirement_id is not None:
        validate_firebase_key(story.requirement_id)
    try:
        saved = await asyncio.to_thread(
            store.update_user_story, uid, project_id, story_id, story
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User story was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update user story %s.", story_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this user story right now.",
        ) from error


@router.delete("/planner/projects/{project_id}/user-stories/{story_id}")
async def delete_user_story(
    project_id: str,
    story_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, str]:
    validate_project_id(project_id)
    validate_firebase_key(story_id)
    try:
        deleted = await asyncio.to_thread(
            store.delete_user_story, uid, project_id, story_id
        )
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User story was not found.",
            )
        return {"status": "deleted", "story_id": story_id}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not delete user story %s.", story_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not delete this user story right now.",
        ) from error


# --- Tasks ---


@router.get("/planner/projects/{project_id}/tasks")
async def list_tasks(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        tasks = await asyncio.to_thread(store.list_tasks, uid, project_id)
        if tasks is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return tasks
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not list tasks for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load tasks right now.",
        ) from error


@router.post(
    "/planner/projects/{project_id}/tasks",
    status_code=status.HTTP_201_CREATED,
)
async def create_task(
    project_id: str,
    task: TaskCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    try:
        saved = await asyncio.to_thread(store.create_task, uid, project_id, task)
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not create task for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not create this task right now.",
        ) from error


@router.put("/planner/projects/{project_id}/tasks/{task_id}")
async def update_task(
    project_id: str,
    task_id: str,
    task: TaskCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_firebase_key(task_id)
    try:
        saved = await asyncio.to_thread(
            store.update_task, uid, project_id, task_id, task
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Task was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update task %s.", task_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this task right now.",
        ) from error


@router.patch("/planner/projects/{project_id}/tasks/{task_id}/status")
async def update_task_status(
    project_id: str,
    task_id: str,
    update: TaskStatusUpdate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_firebase_key(task_id)
    try:
        saved = await asyncio.to_thread(
            store.update_task_status, uid, project_id, task_id, update.status
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Task was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update status for task %s.", task_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this task status right now.",
        ) from error


class TaskContributionCreate(BaseModel):
    note: str = Field(min_length=1, max_length=1000)


@router.post("/planner/projects/{project_id}/tasks/{task_id}/contribution")
async def add_task_contribution(
    project_id: str,
    task_id: str,
    payload: TaskContributionCreate,
    claims: Annotated[dict[str, Any], Depends(get_current_claims)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_project_id(task_id)
    uid = str(claims.get("uid") or "")
    author = str(claims.get("name") or claims.get("email") or "Team Member")
    try:
        updated = await asyncio.to_thread(
            store.add_task_contribution,
            uid,
            project_id,
            task_id,
            author,
            payload.note,
        )
        if updated is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Task was not found.",
            )
        return updated
    except HTTPException:
        raise
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not save contribution for task %s.", task_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save your contribution right now.",
        ) from error


@router.delete("/planner/projects/{project_id}/tasks/{task_id}")
async def delete_task(
    project_id: str,
    task_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, str]:
    validate_project_id(project_id)
    validate_firebase_key(task_id)
    try:
        deleted = await asyncio.to_thread(
            store.delete_task, uid, project_id, task_id
        )
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Task was not found.",
            )
        return {"status": "deleted", "task_id": task_id}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not delete task %s.", task_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not delete this task right now.",
        ) from error


# --- Sprints ---


@router.get("/planner/projects/{project_id}/sprints")
async def list_sprints(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        sprints = await asyncio.to_thread(store.list_sprints, uid, project_id)
        if sprints is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return sprints
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not list sprints for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load sprints right now.",
        ) from error


@router.post(
    "/planner/projects/{project_id}/sprints",
    status_code=status.HTTP_201_CREATED,
)
async def create_sprint(
    project_id: str,
    sprint: SprintCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    try:
        saved = await asyncio.to_thread(
            store.create_sprint, uid, project_id, sprint
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not create sprint for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not create this sprint right now.",
        ) from error


@router.put("/planner/projects/{project_id}/sprints/{sprint_id}")
async def update_sprint(
    project_id: str,
    sprint_id: str,
    sprint: SprintCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_firebase_key(sprint_id)
    try:
        saved = await asyncio.to_thread(
            store.update_sprint, uid, project_id, sprint_id, sprint
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Sprint was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update sprint %s.", sprint_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this sprint right now.",
        ) from error


@router.patch("/planner/projects/{project_id}/sprints/{sprint_id}/status")
async def update_sprint_status(
    project_id: str,
    sprint_id: str,
    update: SprintStatusUpdate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_firebase_key(sprint_id)
    try:
        saved = await asyncio.to_thread(
            store.update_sprint_status, uid, project_id, sprint_id, update.status
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Sprint was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update status for sprint %s.", sprint_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this sprint status right now.",
        ) from error


@router.delete("/planner/projects/{project_id}/sprints/{sprint_id}")
async def delete_sprint(
    project_id: str,
    sprint_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, str]:
    validate_project_id(project_id)
    validate_firebase_key(sprint_id)
    try:
        deleted = await asyncio.to_thread(
            store.delete_sprint, uid, project_id, sprint_id
        )
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Sprint was not found.",
            )
        return {"status": "deleted", "sprint_id": sprint_id}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not delete sprint %s.", sprint_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not delete this sprint right now.",
        ) from error
