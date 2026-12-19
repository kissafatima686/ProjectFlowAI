import asyncio
import logging
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import exceptions as firebase_exceptions

from app.auth import get_current_claims, get_current_uid
from app.firebase_store import FirebaseProjectStore
from app.profile_store import FirebaseProfileStore
from app.schemas import (
    NotificationItem,
    OnboardingProfile,
    UserSettings,
    UserSettingsUpdate,
)
from shared.dependencies import (
    get_profile_store,
    get_project_store,
    validate_firebase_key,
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1", tags=["Auth & Preferences Service"])


@router.put("/auth/onboarding")
async def save_onboarding(
    profile: OnboardingProfile,
    claims: Annotated[dict[str, Any], Depends(get_current_claims)],
    store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> dict[str, Any]:
    email = claims.get("email")
    uid = claims.get("uid")
    if not isinstance(email, str) or not email or not isinstance(uid, str):
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="A verified email address is required to save onboarding.",
        )
    try:
        saved = await asyncio.to_thread(store.save_onboarding, uid, email, profile)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not save onboarding for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save your workspace setup. Please retry.",
        ) from error
    return {"status": "onboarding_complete", "profile": saved}


@router.get("/auth/profile")
async def get_auth_profile(
    claims: Annotated[dict[str, Any], Depends(get_current_claims)],
    store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> dict[str, bool]:
    uid = claims.get("uid")
    if not isinstance(uid, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Firebase token does not contain a valid user ID.",
        )
    try:
        profile = await asyncio.to_thread(store.get_onboarding_profile, uid)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load onboarding for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load your workspace setup. Please retry.",
        ) from error
    return {
        "onboarding_complete": bool(
            isinstance(profile, dict) and profile.get("onboarding_complete") is True
        )
    }


@router.get("/settings", response_model=UserSettings)
async def get_user_settings(
    claims: Annotated[dict[str, Any], Depends(get_current_claims)],
    store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> UserSettings:
    uid = claims.get("uid")
    email = claims.get("email") if isinstance(claims.get("email"), str) else ""
    if not isinstance(uid, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Firebase token does not contain a valid user ID.",
        )
    try:
        data = await asyncio.to_thread(store.get_settings, uid, email)
        return UserSettings.model_validate(data)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load settings for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load your settings right now.",
        ) from error


@router.put("/settings", response_model=UserSettings)
async def update_user_settings(
    update: UserSettingsUpdate,
    claims: Annotated[dict[str, Any], Depends(get_current_claims)],
    store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> UserSettings:
    uid = claims.get("uid")
    email = claims.get("email") if isinstance(claims.get("email"), str) else ""
    if not isinstance(uid, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Firebase token does not contain a valid user ID.",
        )
    try:
        saved = await asyncio.to_thread(
            store.update_settings, uid, email, update
        )
        return UserSettings.model_validate(saved)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not save settings for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not save your settings right now.",
        ) from error


def _build_notifications(
    uid: str,
    project_store: FirebaseProjectStore,
    read_ids: set[str],
) -> list[NotificationItem]:
    projects = project_store.list_projects(uid, 20) or []
    items: list[NotificationItem] = []
    for project in projects:
        project_id = str(project.get("project_id", ""))
        brief = project.get("brief") if isinstance(project.get("brief"), dict) else {}
        project_name = str(brief.get("name", "Project"))
        updated_at = str(project.get("updated_at", ""))
        if project.get("status") == "incomplete":
            nid = f"project-incomplete-{project_id}"
            items.append(
                NotificationItem(
                    notification_id=nid,
                    title=f"{project_name} plan is incomplete",
                    body="Resume AI generation from My Projects to finish the remaining phases.",
                    category="system",
                    severity="warning",
                    read=nid in read_ids,
                    created_at=updated_at,
                )
            )
        risks = project_store.list_risks(uid, project_id) or []
        for risk in risks:
            if risk.get("status") != "Resolved" and risk.get("severity") in {
                "Critical",
                "High",
            }:
                risk_id = str(risk.get("risk_id", ""))
                nid = f"risk-{project_id}-{risk_id}"
                items.append(
                    NotificationItem(
                        notification_id=nid,
                        title=f"{risk.get('severity')} risk in {project_name}: {risk.get('title', 'Risk')}",
                        body=str(risk.get("description", "")),
                        category="risk",
                        severity="critical"
                        if risk.get("severity") == "Critical"
                        else "warning",
                        read=nid in read_ids,
                        created_at=str(risk.get("updated_at", updated_at)),
                    )
                )
        sprints = project_store.list_sprints(uid, project_id) or []
        for sprint in sprints:
            if sprint.get("status") == "Active":
                sprint_id = str(sprint.get("sprint_id", ""))
                nid = f"sprint-active-{project_id}-{sprint_id}"
                items.append(
                    NotificationItem(
                        notification_id=nid,
                        title=f"Active sprint in {project_name}: {sprint.get('name', 'Sprint')}",
                        body=f"Ends {sprint.get('end_date', '')}. Keep committed tasks moving.",
                        category="sprint",
                        severity="info",
                        read=nid in read_ids,
                        created_at=str(sprint.get("updated_at", updated_at)),
                    )
                )
    if not items:
        nid = "system-all-clear"
        items.append(
            NotificationItem(
                notification_id=nid,
                title="All caught up",
                body="No critical risks or pending alerts across your workspace right now.",
                category="system",
                severity="info",
                read=nid in read_ids,
                created_at="",
            )
        )
    return items[:25]


@router.get("/notifications", response_model=list[NotificationItem])
async def list_notifications(
    uid: Annotated[str, Depends(get_current_uid)],
    project_store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    profile_store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> list[NotificationItem]:
    try:
        read_ids = await asyncio.to_thread(
            profile_store.get_read_notification_ids, uid
        )
        return await asyncio.to_thread(
            _build_notifications, uid, project_store, read_ids
        )
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load notifications for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load notifications right now.",
        ) from error


@router.post("/notifications/{notification_id}/read")
async def mark_notification_read(
    notification_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    profile_store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> dict[str, str]:
    validate_firebase_key(notification_id)
    try:
        await asyncio.to_thread(
            profile_store.mark_notifications_read, uid, [notification_id]
        )
        return {"status": "read", "notification_id": notification_id}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not mark notification %s read.", notification_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update notification right now.",
        ) from error


@router.post("/notifications/read-all")
async def mark_all_notifications_read(
    uid: Annotated[str, Depends(get_current_uid)],
    project_store: Annotated[FirebaseProjectStore, Depends(get_project_store)],
    profile_store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
) -> dict[str, str]:
    try:
        read_ids = await asyncio.to_thread(
            profile_store.get_read_notification_ids, uid
        )
        items = await asyncio.to_thread(
            _build_notifications, uid, project_store, read_ids
        )
        await asyncio.to_thread(
            profile_store.mark_notifications_read,
            uid,
            [item.notification_id for item in items],
        )
        return {"status": "read_all"}
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not mark all notifications read for %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not update notifications right now.",
        ) from error
