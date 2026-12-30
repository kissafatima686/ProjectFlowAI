from typing import Any

from .firebase import reference
from .firebase_store import timestamp
from .schemas import OnboardingProfile
from .settings import Settings
from .workspace_store import FirebaseWorkspaceStore


class FirebaseProfileStore:
    def __init__(self, settings: Settings):
        self.settings = settings

    def save_onboarding(
        self,
        uid: str,
        email: str,
        profile: OnboardingProfile,
    ) -> dict[str, Any]:
        profile_ref = reference(f"/users/{uid}/profile", self.settings)
        current = profile_ref.get()
        created_at = (
            current.get("created_at")
            if isinstance(current, dict) and isinstance(current.get("created_at"), str)
            else timestamp()
        )
        updated_at = timestamp()
        record = {
            **profile.model_dump(mode="json"),
            "email": email,
            "onboarding_complete": True,
            "created_at": created_at,
            "updated_at": updated_at,
        }
        if isinstance(current, dict) and isinstance(current.get("workspace_id"), str):
            record["workspace_id"] = current["workspace_id"]
        profile_ref.set(record)
        FirebaseWorkspaceStore(self.settings).ensure_personal_workspace(uid, record)
        saved = profile_ref.get()
        if not isinstance(saved, dict):
            raise RuntimeError("Saved profile disappeared from Firebase.")
        return saved

    def get_onboarding_profile(self, uid: str) -> dict[str, Any] | None:
        profile = reference(f"/users/{uid}/profile", self.settings).get()
        if profile is not None and not isinstance(profile, dict):
            raise RuntimeError("Stored user profile has an invalid shape.")
        if isinstance(profile, dict) and profile.get("onboarding_complete") is True:
            FirebaseWorkspaceStore(self.settings).ensure_personal_workspace(
                uid, profile
            )
            profile = reference(f"/users/{uid}/profile", self.settings).get()
            if not isinstance(profile, dict):
                raise RuntimeError("Stored user profile has an invalid shape.")
        return profile

    def get_settings(self, uid: str, email: str = "") -> dict[str, Any]:
        profile = self.get_onboarding_profile(uid) or {}
        stored = reference(f"/users/{uid}/settings", self.settings).get()
        prefs = stored if isinstance(stored, dict) else {}
        return {
            "email": str(profile.get("email") or email or ""),
            "full_name": str(
                prefs.get("full_name") or profile.get("full_name") or "Workspace User"
            ),
            "workspace_name": str(
                prefs.get("workspace_name")
                or profile.get("workspace_name")
                or "My Workspace"
            ),
            "organization_name": str(
                prefs.get("organization_name")
                if "organization_name" in prefs
                else profile.get("organization_name", "")
            ),
            "role": str(
                prefs.get("role") or profile.get("role") or "Project Manager"
            ),
            "email_notifications": bool(prefs.get("email_notifications", True)),
            "risk_alerts": bool(prefs.get("risk_alerts", True)),
            "sprint_reminders": bool(prefs.get("sprint_reminders", True)),
            "ai_auto_suggestions": bool(prefs.get("ai_auto_suggestions", True)),
            "default_delivery_approach": str(
                prefs.get("default_delivery_approach") or "Agile / Scrum"
            ),
        }

    def update_settings(
        self, uid: str, email: str, settings_update: Any
    ) -> dict[str, Any]:
        now = timestamp()
        record = {
            **settings_update.model_dump(mode="json"),
            "updated_at": now,
        }
        reference(f"/users/{uid}/settings", self.settings).set(record)
        profile_ref = reference(f"/users/{uid}/profile", self.settings)
        current_profile = profile_ref.get()
        if isinstance(current_profile, dict):
            profile_ref.update(
                {
                    "full_name": record["full_name"],
                    "workspace_name": record["workspace_name"],
                    "organization_name": record["organization_name"],
                    "role": record["role"],
                    "updated_at": now,
                }
            )
        return self.get_settings(uid, email=email)

    def get_read_notification_ids(self, uid: str) -> set[str]:
        raw = reference(f"/users/{uid}/notification_reads", self.settings).get()
        if not isinstance(raw, dict):
            return set()
        return {key for key, value in raw.items() if isinstance(key, str) and value}

    def mark_notifications_read(
        self, uid: str, notification_ids: list[str]
    ) -> None:
        if not notification_ids:
            return
        now = timestamp()
        updates = {nid: now for nid in notification_ids if nid}
        if updates:
            reference(f"/users/{uid}/notification_reads", self.settings).update(
                updates
            )

    def get_subscription(self, uid: str) -> dict[str, Any] | None:
        raw = reference(f"/users/{uid}/subscription", self.settings).get()
        if raw is not None and not isinstance(raw, dict):
            return None
        return raw

    def is_exempt_member(self, uid: str) -> bool:
        """Returns True if the user is an invited Team Member (non-owner) in their active workspace."""
        try:
            workspace = FirebaseWorkspaceStore(self.settings).active_workspace(uid)
            role = str(workspace.get("role") or "owner").strip().lower()
            return role != "owner"
        except Exception:
            return False

    def is_transaction_used(self, txn_hash: str) -> bool:
        if not txn_hash:
            return False
        raw = reference(f"/used_payment_txns/{txn_hash}", self.settings).get()
        return raw is not None

    def activate_subscription(
        self, uid: str, txn_hash: str, record: dict[str, Any]
    ) -> dict[str, Any]:
        now = timestamp()
        saved = {
            **record,
            "status": "active",
            "is_active": True,
            "verified_at": now,
            "uid": uid,
        }
        # Reserve the unique transaction ID hash first to prevent replay.
        reference(f"/used_payment_txns/{txn_hash}", self.settings).set(
            {
                "uid": uid,
                "transaction_id": str(record.get("transaction_id") or ""),
                "amount_pkr": record.get("amount_pkr", 1000),
                "verified_at": now,
            }
        )
        reference(f"/users/{uid}/subscription", self.settings).set(saved)
        return saved
