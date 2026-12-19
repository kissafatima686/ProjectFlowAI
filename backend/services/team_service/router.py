import asyncio
import logging
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import exceptions as firebase_exceptions

from app.auth import get_current_claims, get_current_uid
from app.schemas import (
    WorkspaceInvitationAccept,
    WorkspaceInvitationCreate,
    WorkspaceSelection,
)
from app.workspace_store import (
    FirebaseWorkspaceStore,
    InvitationInvalid,
    WorkspaceNotFound,
    WorkspacePermissionDenied,
)
from shared.dependencies import get_workspace_store, validate_firebase_key

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/api/v1", tags=["Team & Workspace Service"])


@router.get("/team")
async def get_team(
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseWorkspaceStore, Depends(get_workspace_store)],
) -> dict[str, Any]:
    try:
        return await asyncio.to_thread(store.get_team, uid)
    except WorkspaceNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load team workspace for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not load your team right now.",
        ) from error


@router.put("/team/active-workspace")
async def set_active_team_workspace(
    selection: WorkspaceSelection,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseWorkspaceStore, Depends(get_workspace_store)],
) -> dict[str, str]:
    validate_firebase_key(selection.workspace_id)
    try:
        return await asyncio.to_thread(
            store.set_active_workspace, uid, selection.workspace_id
        )
    except WorkspaceNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not switch active workspace for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not switch workspaces right now.",
        ) from error


@router.post("/team/invitations", status_code=status.HTTP_201_CREATED)
async def create_team_invitation(
    invitation: WorkspaceInvitationCreate,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseWorkspaceStore, Depends(get_workspace_store)],
) -> dict[str, str]:
    try:
        return await asyncio.to_thread(
            store.create_invitation, uid, invitation.email
        )
    except WorkspacePermissionDenied as error:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail=str(error)
        ) from error
    except WorkspaceNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=str(error)
        ) from error
    except InvitationInvalid as error:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not create workspace invitation for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not create an invitation right now.",
        ) from error


@router.delete("/team/invitations/{invitation_id}")
async def cancel_team_invitation(
    invitation_id: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseWorkspaceStore, Depends(get_workspace_store)],
) -> dict[str, str]:
    validate_firebase_key(invitation_id)
    try:
        cancelled = await asyncio.to_thread(
            store.cancel_invitation, uid, invitation_id
        )
        if not cancelled:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Pending invitation was not found.",
            )
        return {"status": "cancelled"}
    except WorkspacePermissionDenied as error:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail=str(error)
        ) from error
    except WorkspaceNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not cancel workspace invitation %s.", invitation_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not cancel this invitation right now.",
        ) from error


@router.delete("/team/members/{member_uid}")
async def remove_team_member(
    member_uid: str,
    uid: Annotated[str, Depends(get_current_uid)],
    store: Annotated[FirebaseWorkspaceStore, Depends(get_workspace_store)],
) -> dict[str, str]:
    validate_firebase_key(member_uid)
    try:
        removed = await asyncio.to_thread(store.remove_member, uid, member_uid)
        if not removed:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Workspace member was not found.",
            )
        return {"status": "removed"}
    except WorkspacePermissionDenied as error:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN, detail=str(error)
        ) from error
    except WorkspaceNotFound as error:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not remove workspace member %s.", member_uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not remove this member right now.",
        ) from error


@router.post("/team/invitations/{invitation_id}/accept")
async def accept_team_invitation(
    invitation_id: str,
    request: WorkspaceInvitationAccept,
    claims: Annotated[dict[str, Any], Depends(get_current_claims)],
    store: Annotated[FirebaseWorkspaceStore, Depends(get_workspace_store)],
) -> dict[str, str]:
    validate_firebase_key(invitation_id)
    uid = claims.get("uid")
    email = claims.get("email")
    if not isinstance(uid, str) or not isinstance(email, str) or not email:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="A verified email address is required to accept an invitation.",
        )
    try:
        return await asyncio.to_thread(
            store.accept_invitation,
            uid,
            email,
            invitation_id,
            request.token,
        )
    except InvitationInvalid as error:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST, detail=str(error)
        ) from error
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not accept workspace invitation %s.", invitation_id)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not accept this invitation right now.",
        ) from error
