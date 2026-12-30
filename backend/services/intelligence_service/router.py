import asyncio
import logging
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import exceptions as firebase_exceptions

from app.auth import get_current_uid
from app.firebase_store import FirebaseProjectStore, ProjectReadOnlyError
from app.gemini_assistant import GeminiAssistantService
from app.gemini_risks import GeminiRiskAnalyzer
from app.quota import QuotaExceeded
from app.schemas import (
    AssistantChatRequest,
    AssistantChatResponse,
    GeneratedRisks,
    ProjectBrief,
    RiskBatchCreate,
    RiskCreate,
)
from app.settings import Settings, get_settings
from shared.dependencies import (
    get_assistant_service,
    get_project_store,
    get_risk_analyzer,
    validate_firebase_key,
    validate_project_id,
)

logger = logging.getLogger(__name__)
router = APIRouter(
    prefix="/api/v1",
    tags=["AI Intelligence Service (Risks & Assistant)"],
)


# --- Risks & AI Risk Detection ---


@router.get("/planner/projects/{project_id}/risks")
async def list_risks(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        risks = await asyncio.to_thread(store.list_risks, uid, project_id)
        if risks is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return risks
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not list risks for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load risks right now.",
        ) from error


@router.post("/planner/projects/{project_id}/risks/analyze")
async def analyze_risks(
    project_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    analyzer: Annotated[GeminiRiskAnalyzer, Depends(get_risk_analyzer)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeneratedRisks:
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
        return await analyzer.analyze(brief)
    except ProjectReadOnlyError:
        raise
    except QuotaExceeded as error:
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail=str(error),
            headers={"Retry-After": str(error.retry_after_seconds)},
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not analyze risks for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not analyze project risks right now.",
        ) from error
    except HTTPException:
        raise
    except Exception as error:
        logger.exception("AI risk analysis failed for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI could not analyze project risks. Please retry.",
        ) from error


@router.post(
    "/planner/projects/{project_id}/risks/bulk",
    status_code=status.HTTP_201_CREATED,
)
async def create_risks(
    project_id: str,
    request: RiskBatchCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> list[dict[str, Any]]:
    validate_project_id(project_id)
    try:
        created = await asyncio.to_thread(
            store.create_risks, uid, project_id, request.risks
        )
        if created is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Project was not found.",
            )
        return created
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not save risks for project %s.", project_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save these risks right now.",
        ) from error


@router.put("/planner/projects/{project_id}/risks/{risk_id}")
async def update_risk(
    project_id: str,
    risk_id: str,
    risk: RiskCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, Any]:
    validate_project_id(project_id)
    validate_firebase_key(risk_id)
    try:
        saved = await asyncio.to_thread(
            store.update_risk, uid, project_id, risk_id, risk
        )
        if saved is None:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Risk was not found.",
            )
        return saved
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not update risk %s.", risk_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update this risk right now.",
        ) from error


@router.delete("/planner/projects/{project_id}/risks/{risk_id}")
async def delete_risk(
    project_id: str,
    risk_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
) -> dict[str, str]:
    validate_project_id(project_id)
    validate_firebase_key(risk_id)
    try:
        deleted = await asyncio.to_thread(
            store.delete_risk, uid, project_id, risk_id
        )
        if not deleted:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Risk was not found.",
            )
        return {"status": "deleted", "risk_id": risk_id}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not delete risk %s.", risk_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not delete this risk right now.",
        ) from error


# --- AI Project Assistant ---


@router.post("/assistant/chat", response_model=AssistantChatResponse)
async def assistant_chat(
    request: AssistantChatRequest,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    assistant: Annotated[GeminiAssistantService, Depends(get_assistant_service)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> AssistantChatResponse:
    project_context: dict[str, Any] | None = None
    project_name: str | None = None
    if request.project_id is not None:
        validate_project_id(request.project_id)
    try:
        if request.project_id is not None:
            await asyncio.to_thread(
                store.require_owner_or_manager, uid, request.project_id
            )
            project = await asyncio.to_thread(
                store.get_project, uid, request.project_id
            )
            if project is None:
                raise HTTPException(
                    status_code=status.HTTP_404_NOT_FOUND,
                    detail="Project was not found.",
                )
        elif await asyncio.to_thread(store.is_shared_member_only, uid):
            raise ProjectReadOnlyError(
                "AI Assistant is only available to the Project Owner, Team Lead, or Project Manager."
            )
        if request.project_id is not None:
            brief = (
                project.get("brief")
                if isinstance(project.get("brief"), dict)
                else {}
            )
            project_name = str(brief.get("name", "Project"))
            tasks = (
                await asyncio.to_thread(store.list_tasks, uid, request.project_id)
                or []
            )
            sprints = (
                await asyncio.to_thread(
                    store.list_sprints, uid, request.project_id
                )
                or []
            )
            risks = (
                await asyncio.to_thread(store.list_risks, uid, request.project_id)
                or []
            )
            requirements = (
                await asyncio.to_thread(
                    store.list_requirements, uid, request.project_id
                )
                or []
            )
            project_context = {
                "project_name": project_name,
                "brief": brief,
                "tasks": tasks[:25],
                "sprints": sprints[:10],
                "risks": risks[:15],
                "requirements": requirements[:15],
            }

        await asyncio.to_thread(
            store.reserve_generation,
            uid,
            limit=settings.rate_limit_per_day,
            cooldown_seconds=settings.rate_limit_cooldown_seconds,
        )
        reply = await assistant.reply(
            request.message,
            request.history,
            project_context=project_context,
        )
        return AssistantChatResponse(
            reply=reply,
            project_id=request.project_id,
            project_name=project_name,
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
        logger.exception("Could not load assistant context for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not reach the assistant right now.",
        ) from error
    except HTTPException:
        raise
    except Exception as error:
        logger.exception("AI assistant chat failed for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="AI assistant could not reply right now. Please retry.",
        ) from error
