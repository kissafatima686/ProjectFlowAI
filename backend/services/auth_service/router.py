import asyncio
import base64
import binascii
import logging
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import exceptions as firebase_exceptions

from app.auth import get_current_claims, get_current_uid
from app.firebase_store import FirebaseProjectStore
from app.gemini_receipt import (
    GeminiReceiptVerifier,
    evaluate_receipt,
    hash_txn_id,
    normalize_txn_id,
)
from app.profile_store import FirebaseProfileStore
from app.schemas import (
    NotificationItem,
    OnboardingProfile,
    SubscriptionStatusResponse,
    SubscriptionVerifyRequest,
    UserSettings,
    UserSettingsUpdate,
)
from app.settings import Settings, get_settings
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


_MAX_RECEIPT_BYTES = 5 * 1024 * 1024  # 5 MB


def _subscription_config_fields(settings: Settings) -> dict[str, Any]:
    return {
        "amount_pkr": settings.subscription_amount_pkr,
        "plan_name": f"Full Access (PKR {settings.subscription_amount_pkr:,})",
        "recipient_name": settings.subscription_recipient_name,
        "recipient_account": settings.subscription_recipient_account,
        "recipient_bank": settings.subscription_recipient_bank,
    }


def get_receipt_verifier(
    settings: Annotated[Settings, Depends(get_settings)],
) -> GeminiReceiptVerifier:
    return GeminiReceiptVerifier(settings)


@router.get("/subscription/status", response_model=SubscriptionStatusResponse)
async def get_subscription_status(
    uid: Annotated[str, Depends(get_current_uid)],
    profile_store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> SubscriptionStatusResponse:
    cfg = _subscription_config_fields(settings)
    try:
        is_exempt = await asyncio.to_thread(profile_store.is_exempt_member, uid)
        if is_exempt:
            return SubscriptionStatusResponse(
                is_active=True,
                is_exempt_member=True,
                status="exempt_member",
                message="Invited Team Members have free access — no subscription required.",
                **cfg,
            )
        stored = await asyncio.to_thread(profile_store.get_subscription, uid)
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not load subscription status for %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Could not check subscription status right now.",
        ) from error

    if isinstance(stored, dict) and stored.get("is_active") is True:
        return SubscriptionStatusResponse(
            is_active=True,
            is_exempt_member=False,
            status="active",
            payment_method=str(stored.get("payment_method") or ""),
            transaction_id=str(stored.get("transaction_id") or ""),
            transaction_date=str(stored.get("transaction_date") or ""),
            transaction_time=str(stored.get("transaction_time") or ""),
            sender_name=str(stored.get("sender_name") or ""),
            verified_at=str(stored.get("verified_at") or ""),
            message="Your Full Access subscription is active.",
            **cfg,
        )

    return SubscriptionStatusResponse(
        is_active=False,
        is_exempt_member=False,
        status="unpaid",
        message=(
            f"Pay PKR {settings.subscription_amount_pkr:,} and upload your "
            "payment screenshot for instant automated verification."
        ),
        **cfg,
    )


@router.post(
    "/subscription/verify-screenshot",
    response_model=SubscriptionStatusResponse,
)
async def verify_subscription_screenshot(
    payload: SubscriptionVerifyRequest,
    uid: Annotated[str, Depends(get_current_uid)],
    profile_store: Annotated[FirebaseProfileStore, Depends(get_profile_store)],
    verifier: Annotated[GeminiReceiptVerifier, Depends(get_receipt_verifier)],
    settings: Annotated[Settings, Depends(get_settings)],
) -> SubscriptionStatusResponse:
    cfg = _subscription_config_fields(settings)

    # Team members never need to pay or upload a receipt.
    is_exempt = await asyncio.to_thread(profile_store.is_exempt_member, uid)
    if is_exempt:
        return SubscriptionStatusResponse(
            is_active=True,
            is_exempt_member=True,
            status="exempt_member",
            message="Invited Team Members have free access — no payment required.",
            **cfg,
        )

    raw_b64 = payload.image_base64.strip()
    if "," in raw_b64 and raw_b64.startswith("data:"):
        raw_b64 = raw_b64.split(",", 1)[1]
    try:
        image_bytes = base64.b64decode(raw_b64, validate=True)
    except (binascii.Error, ValueError) as error:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid image encoding. Please re-upload your screenshot.",
        ) from error

    if not image_bytes:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="The uploaded screenshot is empty.",
        )
    if len(image_bytes) > _MAX_RECEIPT_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Screenshot must be 5 MB or smaller.",
        )

    try:
        extraction = await verifier.extract(image_bytes, payload.mime_type)
    except RuntimeError as error:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=str(error),
        ) from error
    except Exception as error:
        logger.exception("Receipt verification failed for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Could not inspect the payment screenshot right now. Please retry.",
        ) from error

    norm_txn = normalize_txn_id(extraction.transaction_id)
    txn_hash = hash_txn_id(norm_txn) if len(norm_txn) >= 4 else ""
    is_duplicate = False
    if txn_hash:
        try:
            is_duplicate = await asyncio.to_thread(
                profile_store.is_transaction_used, txn_hash
            )
        except firebase_exceptions.FirebaseError as error:
            logger.exception("Could not check transaction uniqueness for %s.", uid)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Could not verify transaction uniqueness right now.",
            ) from error

    approved, checks, summary = evaluate_receipt(
        extraction,
        settings,
        is_duplicate_txn=is_duplicate,
    )

    if not approved:
        return SubscriptionStatusResponse(
            is_active=False,
            is_exempt_member=False,
            status="rejected",
            payment_method=payload.payment_method,
            transaction_id=extraction.transaction_id,
            transaction_date=extraction.transaction_date,
            transaction_time=extraction.transaction_time,
            sender_name=extraction.sender_name,
            message=summary,
            checks=checks,
            **cfg,
        )

    try:
        activated = await asyncio.to_thread(
            profile_store.activate_subscription,
            uid,
            txn_hash,
            {
                "plan_name": cfg["plan_name"],
                "amount_pkr": extraction.amount_pkr,
                "payment_method": payload.payment_method,
                "transaction_id": extraction.transaction_id,
                "transaction_date": extraction.transaction_date,
                "transaction_time": extraction.transaction_time,
                "sender_name": extraction.sender_name,
                "recipient_name": extraction.recipient_name,
                "recipient_account": extraction.recipient_account,
                "filename": payload.filename,
            },
        )
    except firebase_exceptions.FirebaseError as error:
        logger.exception("Could not activate subscription for user %s.", uid)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Payment looked valid, but activation failed. Please retry.",
        ) from error

    return SubscriptionStatusResponse(
        is_active=True,
        is_exempt_member=False,
        status="active",
        payment_method=payload.payment_method,
        transaction_id=extraction.transaction_id,
        transaction_date=extraction.transaction_date,
        transaction_time=extraction.transaction_time,
        sender_name=extraction.sender_name,
        verified_at=str(activated.get("verified_at") or ""),
        message=summary,
        checks=checks,
        **cfg,
    )
