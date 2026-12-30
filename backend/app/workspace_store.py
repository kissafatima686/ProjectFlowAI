import hashlib
import hmac
import secrets
from datetime import datetime, timedelta, timezone
from typing import Any

from .firebase import reference
from .settings import Settings


def _timestamp(value: datetime | None = None) -> str:
    return (value or datetime.now(timezone.utc)).isoformat()


class WorkspaceStoreError(Exception):
    pass


class WorkspaceNotFound(WorkspaceStoreError):
    pass


class WorkspacePermissionDenied(WorkspaceStoreError):
    pass


class InvitationInvalid(WorkspaceStoreError):
    pass


class FirebaseWorkspaceStore:
    def __init__(self, settings: Settings):
        self.settings = settings

    def ensure_personal_workspace(
        self, uid: str, profile: dict[str, Any]
    ) -> dict[str, Any]:
        memberships = reference(f"/users/{uid}/workspaces", self.settings).get()
        if not isinstance(memberships, dict):
            memberships = {}

        personal_id = uid
        workspace_ref = reference(f"/workspaces/{personal_id}", self.settings)
        workspace = workspace_ref.get()
        if not isinstance(workspace, dict):
            workspace = {}
        now = _timestamp()
        created_at = workspace.get("created_at")
        if not isinstance(created_at, str):
            created_at = now

        existing_members = workspace.get("members")
        if not isinstance(existing_members, dict):
            existing_members = {}
        owner = {
            "uid": uid,
            "email": profile.get("email", ""),
            "full_name": profile.get("full_name", ""),
            "role": "owner",
            "joined_at": existing_members.get(uid, {}).get("joined_at", now)
            if isinstance(existing_members.get(uid), dict)
            else now,
        }
        updates: dict[str, Any] = {
            f"workspaces/{personal_id}/workspace_id": personal_id,
            f"workspaces/{personal_id}/name": profile.get(
                "workspace_name", workspace.get("name", "Workspace")
            ),
            f"workspaces/{personal_id}/organization_name": profile.get(
                "organization_name", workspace.get("organization_name", "")
            ),
            f"workspaces/{personal_id}/owner_uid": workspace.get("owner_uid", uid),
            f"workspaces/{personal_id}/created_at": created_at,
            f"workspaces/{personal_id}/updated_at": now,
            f"workspaces/{personal_id}/members/{uid}": owner,
            f"users/{uid}/workspaces/{personal_id}": {
                "workspace_id": personal_id,
                "role": "owner",
                "joined_at": owner["joined_at"],
            },
        }

        existing_projects = workspace.get("projects")
        if not isinstance(existing_projects, dict):
            existing_projects = {}
        legacy_projects = reference(
            f"/users/{uid}/projects", self.settings
        ).get()
        if isinstance(legacy_projects, dict):
            for project_id, project in legacy_projects.items():
                if isinstance(project_id, str) and isinstance(project, dict):
                    if project_id not in existing_projects:
                        updates[
                            f"workspaces/{personal_id}/projects/{project_id}"
                        ] = project
            updates[f"users/{uid}/projects"] = None

        active_id = profile.get("workspace_id")
        if not isinstance(active_id, str) or active_id not in memberships:
            active_id = personal_id
        updates[f"users/{uid}/profile/workspace_id"] = active_id
        updates[f"users/{uid}/profile/updated_at"] = now
        reference("/", self.settings).update(updates)
        workspace_record = {
            **workspace,
            "workspace_id": personal_id,
            "name": profile.get("workspace_name", workspace.get("name", "Workspace")),
            "organization_name": profile.get(
                "organization_name", workspace.get("organization_name", "")
            ),
            "owner_uid": workspace.get("owner_uid", uid),
            "created_at": created_at,
            "updated_at": now,
        }
        return {
            **workspace_record,
            "members": {**existing_members, uid: owner},
            "active_workspace_id": active_id,
            "role": memberships.get(active_id, {}).get("role", "owner")
            if isinstance(memberships.get(active_id), dict)
            else "owner",
        }

    def workspace_ids(self, uid: str) -> list[str]:
        memberships = reference(f"/users/{uid}/workspaces", self.settings).get()
        if not isinstance(memberships, dict):
            return []
        workspace_ids: list[str] = []
        for workspace_id, membership in memberships.items():
            if not isinstance(workspace_id, str) or not isinstance(membership, dict):
                continue
            workspace_member = reference(
                f"/workspaces/{workspace_id}/members/{uid}", self.settings
            ).get()
            if (
                isinstance(workspace_member, dict)
                and workspace_member.get("role") in ("owner", "member")
                and workspace_member.get("role") == membership.get("role")
            ):
                workspace_ids.append(workspace_id)
        return workspace_ids

    def active_workspace(self, uid: str) -> dict[str, Any]:
        profile = reference(f"/users/{uid}/profile", self.settings).get()
        if not isinstance(profile, dict):
            raise WorkspaceNotFound("Complete onboarding before using a workspace.")
        workspace_id = profile.get("workspace_id")
        if not isinstance(workspace_id, str):
            raise WorkspaceNotFound("Your account is not connected to a workspace.")
        membership = reference(
            f"/users/{uid}/workspaces/{workspace_id}", self.settings
        ).get()
        workspace_member = reference(
            f"/workspaces/{workspace_id}/members/{uid}", self.settings
        ).get()
        workspace = reference(f"/workspaces/{workspace_id}", self.settings).get()
        if (
            not isinstance(membership, dict)
            or not isinstance(workspace_member, dict)
            or workspace_member.get("role") != membership.get("role")
            or not isinstance(workspace, dict)
        ):
            raise WorkspaceNotFound("Your active workspace was not found.")
        return {
            **workspace,
            "workspace_id": workspace_id,
            "role": workspace_member.get("role"),
        }

    def available_workspaces(self, uid: str) -> list[dict[str, str]]:
        memberships = reference(f"/users/{uid}/workspaces", self.settings).get()
        if not isinstance(memberships, dict):
            return []
        workspaces = []
        for workspace_id in self.workspace_ids(uid):
            workspace = reference(f"/workspaces/{workspace_id}", self.settings).get()
            membership = memberships.get(workspace_id)
            if not isinstance(workspace, dict) or not isinstance(membership, dict):
                continue
            workspaces.append(
                {
                    "workspace_id": workspace_id,
                    "name": str(workspace.get("name", "Workspace")),
                    "role": str(membership.get("role", "member")),
                }
            )
        return workspaces

    def set_active_workspace(self, uid: str, workspace_id: str) -> dict[str, str]:
        profile_ref = reference(f"/users/{uid}/profile", self.settings)
        profile = profile_ref.get()
        if not isinstance(profile, dict):
            raise WorkspaceNotFound("Complete onboarding before using a workspace.")
        membership = reference(
            f"/users/{uid}/workspaces/{workspace_id}", self.settings
        ).get()
        workspace_member = reference(
            f"/workspaces/{workspace_id}/members/{uid}", self.settings
        ).get()
        workspace = reference(f"/workspaces/{workspace_id}", self.settings).get()
        if (
            not isinstance(membership, dict)
            or not isinstance(workspace_member, dict)
            or workspace_member.get("role") != membership.get("role")
            or not isinstance(workspace, dict)
        ):
            raise WorkspaceNotFound("You are not a member of that workspace.")
        profile_ref.update(
            {"workspace_id": workspace_id, "updated_at": _timestamp()}
        )
        return {
            "workspace_id": workspace_id,
            "workspace_name": str(workspace.get("name", "Workspace")),
        }

    def get_team(self, uid: str) -> dict[str, Any]:
        # If user joined a specific project via invite link and owns no projects,
        # show that specific project's owner as Owner and this user as Member.
        shared_map = reference(f"/user_shared_projects/{uid}", self.settings).get()
        if isinstance(shared_map, dict) and shared_map:
            own_projects = reference(
                f"/workspaces/{uid}/projects", self.settings
            ).get()
            if not isinstance(own_projects, dict) or not own_projects:
                first_pid, first_meta = next(iter(shared_map.items()))
                if isinstance(first_meta, dict):
                    shared_ws = str(first_meta.get("workspace_id") or "")
                    project_name = str(
                        first_meta.get("project_name") or "Shared Project"
                    )
                    if shared_ws:
                        ws_members = (
                            reference(
                                f"/workspaces/{shared_ws}/members", self.settings
                            ).get()
                            or {}
                        )
                        owner_rows = [
                            {"uid": mid, **rec, "role": "owner"}
                            for mid, rec in ws_members.items()
                            if isinstance(mid, str)
                            and isinstance(rec, dict)
                            and rec.get("role") == "owner"
                        ] if isinstance(ws_members, dict) else []
                        shared_members = (
                            reference(
                                f"/workspaces/{shared_ws}/projects/{first_pid}/shared_members",
                                self.settings,
                            ).get()
                            or {}
                        )
                        joined_rows = [
                            {
                                "uid": str(rec.get("uid") or mid),
                                "full_name": str(
                                    rec.get("name")
                                    or rec.get("email")
                                    or "Team Member"
                                ),
                                "email": str(rec.get("email") or ""),
                                "role": "member",
                                "joined_at": str(rec.get("joined_at") or ""),
                            }
                            for mid, rec in shared_members.items()
                            if isinstance(rec, dict)
                        ] if isinstance(shared_members, dict) else []
                        return {
                            "workspace_id": shared_ws,
                            "workspace_name": project_name,
                            "role": "member",
                            "workspaces": [
                                {
                                    "workspace_id": shared_ws,
                                    "name": project_name,
                                    "role": "member",
                                }
                            ],
                            "members": owner_rows + joined_rows,
                            "invitations": [],
                        }

        workspace = self.active_workspace(uid)
        workspace_id = workspace["workspace_id"]
        members = reference(
            f"/workspaces/{workspace_id}/members", self.settings
        ).get()
        invitations = reference(
            f"/workspaces/{workspace_id}/invitations", self.settings
        ).get()
        member_rows = [
            {"uid": member_id, **record}
            for member_id, record in (members or {}).items()
            if isinstance(member_id, str) and isinstance(record, dict)
        ] if isinstance(members, dict) else []
        invite_rows = []
        if workspace["role"] == "owner" and isinstance(invitations, dict):
            invite_rows = [
                {
                    "invitation_id": invitation_id,
                    "email": record.get("email", ""),
                    "status": record.get("status", "pending"),
                    "created_at": record.get("created_at", ""),
                    "expires_at": record.get("expires_at", ""),
                    "created_by": record.get("created_by", ""),
                }
                for invitation_id, record in invitations.items()
                if isinstance(invitation_id, str)
                and isinstance(record, dict)
                and record.get("status") == "pending"
                and not self._invitation_expired(record)
            ]
        return {
            "workspace_id": workspace_id,
            "workspace_name": workspace.get("name", "Workspace"),
            "role": workspace["role"],
            "workspaces": self.available_workspaces(uid),
            "members": member_rows,
            "invitations": invite_rows,
        }

    def create_invitation(self, uid: str, email: str) -> dict[str, str]:
        workspace = self.active_workspace(uid)
        if workspace["role"] != "owner":
            raise WorkspacePermissionDenied(
                "Only a workspace owner can invite members."
            )
        normalized_email = email.strip().casefold()
        if not normalized_email:
            raise InvitationInvalid("An email address is required.")

        team = self.get_team(uid)
        if any(
            str(member.get("email", "")).casefold() == normalized_email
            for member in team["members"]
        ):
            raise InvitationInvalid("This account is already a workspace member.")
        if any(
            str(invitation.get("email", "")).casefold() == normalized_email
            for invitation in team["invitations"]
        ):
            raise InvitationInvalid("A pending invitation already exists for this email.")

        invitations_ref = reference(
            f"/workspaces/{workspace['workspace_id']}/invitations",
            self.settings,
        )
        invitation_ref = invitations_ref.push()
        invitation_id = invitation_ref.key
        if not invitation_id:
            raise RuntimeError("Firebase did not create an invitation ID.")
        token = secrets.token_urlsafe(32)
        now = datetime.now(timezone.utc)
        expires_at = (now + timedelta(days=7)).isoformat()
        record = {
            "workspace_id": workspace["workspace_id"],
            "email": normalized_email,
            "token_hash": hashlib.sha256(token.encode()).hexdigest(),
            "status": "pending",
            "created_by": uid,
            "created_at": now.isoformat(),
            "expires_at": expires_at,
        }
        reference("/", self.settings).update(
            {
                f"workspaces/{workspace['workspace_id']}/invitations/{invitation_id}": record,
                f"workspace_invitations/{invitation_id}": {
                    "workspace_id": workspace["workspace_id"]
                },
            }
        )
        return {
            "invitation_id": invitation_id,
            "token": token,
            "expires_at": expires_at,
            "workspace_name": str(workspace.get("name", "Workspace")),
        }

    def cancel_invitation(self, uid: str, invitation_id: str) -> bool:
        workspace = self.active_workspace(uid)
        if workspace["role"] != "owner":
            raise WorkspacePermissionDenied(
                "Only a workspace owner can cancel invitations."
            )
        invitation_ref = reference(
            f"/workspaces/{workspace['workspace_id']}/invitations/{invitation_id}",
            self.settings,
        )
        invitation = invitation_ref.get()
        if not isinstance(invitation, dict) or invitation.get("status") != "pending":
            return False
        reference("/", self.settings).update(
            {
                f"workspaces/{workspace['workspace_id']}/invitations/{invitation_id}": None,
                f"workspace_invitations/{invitation_id}": None,
            }
        )
        return True

    def remove_member(self, uid: str, member_uid: str) -> bool:
        workspace = self.active_workspace(uid)
        if workspace["role"] != "owner":
            raise WorkspacePermissionDenied(
                "Only a workspace owner can remove members."
            )
        member_ref = reference(
            f"/workspaces/{workspace['workspace_id']}/members/{member_uid}",
            self.settings,
        )
        member = member_ref.get()
        if not isinstance(member, dict):
            return False
        if member_uid == workspace.get("owner_uid") or member.get("role") == "owner":
            raise WorkspacePermissionDenied(
                "A workspace owner cannot be removed."
            )

        updates: dict[str, Any] = {
            f"workspaces/{workspace['workspace_id']}/members/{member_uid}": None,
            f"users/{member_uid}/workspaces/{workspace['workspace_id']}": None,
        }
        member_profile = reference(
            f"/users/{member_uid}/profile", self.settings
        ).get()
        if (
            isinstance(member_profile, dict)
            and member_profile.get("workspace_id") == workspace["workspace_id"]
        ):
            personal_membership = reference(
                f"/users/{member_uid}/workspaces/{member_uid}", self.settings
            ).get()
            personal_workspace = reference(
                f"/workspaces/{member_uid}", self.settings
            ).get()
            fallback_workspace = (
                member_uid
                if isinstance(personal_membership, dict)
                and personal_membership.get("role") == "owner"
                and isinstance(personal_workspace, dict)
                else None
            )
            updates[f"users/{member_uid}/profile/workspace_id"] = fallback_workspace
            updates[f"users/{member_uid}/profile/updated_at"] = _timestamp()
        reference("/", self.settings).update(updates)
        return True

    def accept_invitation(
        self,
        uid: str,
        email: str,
        invitation_id: str,
        token: str,
    ) -> dict[str, str]:
        index = reference(
            f"/workspace_invitations/{invitation_id}", self.settings
        ).get()
        if not isinstance(index, dict) or not isinstance(
            index.get("workspace_id"), str
        ):
            raise InvitationInvalid("This invitation is invalid or has expired.")
        workspace_id = index["workspace_id"]
        invitation_ref = reference(
            f"/workspaces/{workspace_id}/invitations/{invitation_id}",
            self.settings,
        )
        initial = invitation_ref.get()
        if not isinstance(initial, dict):
            raise InvitationInvalid("This invitation is invalid or has expired.")
        self._validate_invitation(initial, email, token, accepting_uid=uid)

        rejected: list[InvitationInvalid] = []

        def claim(current: dict[str, Any] | None) -> dict[str, Any] | None:
            rejected.clear()
            if not isinstance(current, dict):
                rejected.append(InvitationInvalid("This invitation is invalid."))
                return current
            try:
                self._validate_invitation(
                    current, email, token, accepting_uid=uid
                )
            except InvitationInvalid as error:
                rejected.append(error)
                return current
            if current.get("status") == "accepted":
                return current
            return {
                **current,
                "status": "accepted",
                "accepted_uid": uid,
                "accepted_at": _timestamp(),
            }

        claimed = invitation_ref.transaction(claim)
        if rejected:
            raise rejected[0]
        if not isinstance(claimed, dict) or claimed.get("accepted_uid") != uid:
            raise InvitationInvalid("This invitation has already been used.")

        profile = reference(f"/users/{uid}/profile", self.settings).get()
        full_name = profile.get("full_name", "") if isinstance(profile, dict) else ""
        joined_at = claimed.get("accepted_at", _timestamp())
        member = {
            "uid": uid,
            "email": email.strip(),
            "full_name": full_name,
            "role": "member",
            "joined_at": joined_at,
        }
        reference("/", self.settings).update(
            {
                f"workspaces/{workspace_id}/members/{uid}": member,
                f"users/{uid}/workspaces/{workspace_id}": {
                    "workspace_id": workspace_id,
                    "role": "member",
                    "joined_at": joined_at,
                },
                f"users/{uid}/profile/workspace_id": workspace_id,
                f"users/{uid}/profile/updated_at": _timestamp(),
            }
        )
        workspace = reference(f"/workspaces/{workspace_id}", self.settings).get()
        return {
            "workspace_id": workspace_id,
            "workspace_name": workspace.get("name", "Workspace")
            if isinstance(workspace, dict)
            else "Workspace",
        }

    @staticmethod
    def _validate_invitation(
        invitation: dict[str, Any],
        email: str,
        token: str,
        *,
        accepting_uid: str | None = None,
    ) -> None:
        expected_email = invitation.get("email")
        if not isinstance(expected_email, str) or not hmac.compare_digest(
            expected_email.casefold(), email.strip().casefold()
        ):
            raise InvitationInvalid(
                "Sign in with the email address this invitation was sent to."
            )
        token_hash = invitation.get("token_hash")
        if not isinstance(token_hash, str) or not hmac.compare_digest(
            token_hash, hashlib.sha256(token.encode()).hexdigest()
        ):
            raise InvitationInvalid("This invitation link is invalid.")
        status_value = invitation.get("status")
        if status_value == "accepted" and invitation.get("accepted_uid") == accepting_uid:
            return
        if status_value != "pending":
            raise InvitationInvalid("This invitation has already been used.")
        expires_at = invitation.get("expires_at")
        if not isinstance(expires_at, str):
            raise InvitationInvalid("This invitation has expired.")
        try:
            expiration = datetime.fromisoformat(expires_at)
        except ValueError as error:
            raise InvitationInvalid("This invitation has an invalid expiry.") from error
        if expiration.tzinfo is None:
            expiration = expiration.replace(tzinfo=timezone.utc)
        expired = expiration <= datetime.now(timezone.utc)
        if expired:
            raise InvitationInvalid("This invitation has expired.")

    @staticmethod
    def _invitation_expired(invitation: dict[str, Any]) -> bool:
        expires_at = invitation.get("expires_at")
        if not isinstance(expires_at, str):
            return True
        try:
            expiration = datetime.fromisoformat(expires_at)
        except ValueError:
            return True
        if expiration.tzinfo is None:
            expiration = expiration.replace(tzinfo=timezone.utc)
        return expiration <= datetime.now(timezone.utc)
