import logging
from typing import Annotated

from fastapi import Depends, HTTPException, status

from app.firebase_store import FirebaseProjectStore
from app.gemini import GeminiPlanGenerator
from app.gemini_assistant import GeminiAssistantService
from app.gemini_requirements import GeminiRequirementGenerator
from app.gemini_risks import GeminiRiskAnalyzer
from app.gemini_user_stories import GeminiUserStoryGenerator
from app.planner_service import PlannerService
from app.profile_store import FirebaseProfileStore
from app.settings import Settings, get_settings
from app.workspace_store import FirebaseWorkspaceStore

logger = logging.getLogger(__name__)


def validate_firebase_key(value: str) -> None:
    if not value or any(character in value for character in ".#$[]/"):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Resource was not found.",
        )


def validate_project_id(project_id: str) -> None:
    try:
        validate_firebase_key(project_id)
    except HTTPException as error:
        raise HTTPException(
            status_code=error.status_code,
            detail="Project was not found.",
        ) from error


def get_planner_service(
    settings: Annotated[Settings, Depends(get_settings)],
) -> PlannerService:
    try:
        settings.validate_runtime()
        return PlannerService(
            FirebaseProjectStore(settings),
            GeminiPlanGenerator(settings),
            daily_limit=settings.rate_limit_per_day,
            cooldown_seconds=settings.rate_limit_cooldown_seconds,
        )
    except RuntimeError as error:
        logger.error("Planner backend configuration is incomplete: %s", error)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="The Planner backend is not configured. Check backend/.env.",
        ) from error


def get_profile_store(
    settings: Annotated[Settings, Depends(get_settings)],
) -> FirebaseProfileStore:
    try:
        settings.validate_firebase_runtime()
        return FirebaseProfileStore(settings)
    except RuntimeError as error:
        logger.error(
            "Firebase profile storage configuration is incomplete: %s", error
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Profile storage is not configured. Check backend/.env.",
        ) from error


def get_workspace_store(
    settings: Annotated[Settings, Depends(get_settings)],
) -> FirebaseWorkspaceStore:
    try:
        settings.validate_firebase_runtime()
        return FirebaseWorkspaceStore(settings)
    except RuntimeError as error:
        logger.error("Firebase workspace configuration is incomplete: %s", error)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Workspace storage is not configured. Check backend/.env.",
        ) from error


def get_project_store(
    settings: Annotated[Settings, Depends(get_settings)],
) -> FirebaseProjectStore:
    try:
        settings.validate_firebase_runtime()
        return FirebaseProjectStore(settings)
    except RuntimeError as error:
        logger.error(
            "Firebase project storage configuration is incomplete: %s", error
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Project storage is not configured. Check backend/.env.",
        ) from error


def get_requirement_generator(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeminiRequirementGenerator:
    try:
        settings.validate_runtime()
        return GeminiRequirementGenerator(settings)
    except RuntimeError as error:
        logger.error(
            "Requirement generator configuration is incomplete: %s", error
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI requirements are not configured. Check backend/.env.",
        ) from error


def get_user_story_generator(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeminiUserStoryGenerator:
    try:
        settings.validate_runtime()
        return GeminiUserStoryGenerator(settings)
    except RuntimeError as error:
        logger.error(
            "User story generator configuration is incomplete: %s", error
        )
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI user stories are not configured. Check backend/.env.",
        ) from error


def get_risk_analyzer(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeminiRiskAnalyzer:
    try:
        settings.validate_runtime()
        return GeminiRiskAnalyzer(settings)
    except RuntimeError as error:
        logger.error("Risk analyzer configuration is incomplete: %s", error)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI risk analysis is not configured. Check backend/.env.",
        ) from error


def get_assistant_service(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeminiAssistantService:
    try:
        settings.validate_runtime()
        return GeminiAssistantService(settings)
    except RuntimeError as error:
        logger.error("Assistant service configuration is incomplete: %s", error)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="AI assistant is not configured. Check backend/.env.",
        ) from error
