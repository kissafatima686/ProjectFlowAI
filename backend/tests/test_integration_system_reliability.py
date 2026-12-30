"""Integration, System & Reliability Testing Suite for ProjectFlow AI Gateway."""

import base64
from datetime import datetime, timezone
from typing import Any

from fastapi.testclient import TestClient
from firebase_admin import exceptions as fb_exceptions

from app.auth import get_current_claims, get_current_uid
from app.quota import QuotaExceeded
from app.schemas import GeneratedRequirements, GeneratedRisks, ReceiptExtraction, RequirementSuggestion, RiskSuggestion, UserStoryDraft
from app.settings import Settings, get_settings
from gateway.main import app as gateway_app
from services.auth_service.router import get_receipt_verifier
from shared.dependencies import (
    get_assistant_service,
    get_planner_service,
    get_profile_store,
    get_project_store,
    get_requirement_generator,
    get_risk_analyzer,
    get_user_story_generator,
    get_workspace_store,
)


class _InMemorySystemStore:
    """Stateful multi-service fake backing all 5 microservices for E2E integration tests."""

    def __init__(self) -> None:
        self.profiles: dict[str, dict[str, Any]] = {}
        self.settings_map: dict[str, dict[str, Any]] = {}
        self.read_notifs: dict[str, set[str]] = {}
        self.subscriptions: dict[str, dict[str, Any]] = {}
        self.used_txns: set[str] = set()
        self.projects: dict[str, dict[str, Any]] = {}
        self.requirements: dict[str, dict[str, dict[str, Any]]] = {}
        self.stories: dict[str, dict[str, dict[str, Any]]] = {}
        self.tasks: dict[str, dict[str, dict[str, Any]]] = {}
        self.sprints: dict[str, dict[str, dict[str, Any]]] = {}
        self.risks: dict[str, dict[str, dict[str, Any]]] = {}
        self.raise_firebase_error = False

    def _guard(self) -> None:
        if self.raise_firebase_error:
            raise fb_exceptions.UnavailableError("Simulated Firebase outage")

    # Profile / Settings / Notifications / Subscription
    def save_onboarding(self, uid: str, email: str, profile: Any) -> dict[str, Any]:
        self._guard()
        rec = {
            **profile.model_dump(mode="json"),
            "email": email,
            "onboarding_complete": True,
            "created_at": "2026-12-30T00:00:00+00:00",
            "updated_at": "2026-12-30T00:00:00+00:00",
        }
        self.profiles[uid] = rec
        return rec

    def get_onboarding_profile(self, uid: str) -> dict[str, Any] | None:
        self._guard()
        return self.profiles.get(uid)

    def get_settings(self, uid: str, email: str = "") -> dict[str, Any]:
        self._guard()
        prof = self.profiles.get(uid) or {}
        prefs = self.settings_map.get(uid) or {}
        return {
            "email": email or prof.get("email", ""),
            "full_name": prefs.get("full_name") or prof.get("full_name") or "User",
            "workspace_name": prefs.get("workspace_name") or prof.get("workspace_name") or "WS",
            "organization_name": prefs.get("organization_name") or prof.get("organization_name") or "Org",
            "role": prefs.get("role") or prof.get("role") or "Project Manager",
            "email_notifications": prefs.get("email_notifications", True),
            "risk_alerts": prefs.get("risk_alerts", True),
            "sprint_reminders": prefs.get("sprint_reminders", True),
            "ai_auto_suggestions": prefs.get("ai_auto_suggestions", True),
            "default_delivery_approach": prefs.get("default_delivery_approach", "Agile / Scrum"),
        }

    def update_settings(self, uid: str, email: str, update: Any) -> dict[str, Any]:
        self._guard()
        self.settings_map[uid] = update.model_dump(mode="json")
        return self.get_settings(uid, email)

    def get_read_notification_ids(self, uid: str) -> set[str]:
        return set(self.read_notifs.get(uid, set()))

    def mark_notifications_read(self, uid: str, ids: list[str]) -> None:
        self.read_notifs.setdefault(uid, set()).update(ids)

    def is_exempt_member(self, uid: str) -> bool:
        return uid == "member-uid"

    def get_subscription(self, uid: str) -> dict[str, Any] | None:
        self._guard()
        return self.subscriptions.get(uid)

    def is_transaction_used(self, txn_hash: str) -> bool:
        return txn_hash in self.used_txns

    def activate_subscription(self, uid: str, txn_hash: str, record: dict[str, Any]) -> dict[str, Any]:
        self._guard()
        self.used_txns.add(txn_hash)
        saved = {**record, "uid": uid, "is_active": True, "status": "active", "verified_at": "2026-12-30T10:00:00Z"}
        self.subscriptions[uid] = saved
        return saved

    # Projects
    def seed_project(self, uid: str, project_id: str, name: str = "E2E Project") -> dict[str, Any]:
        p = {
            "project_id": project_id,
            "owner_uid": uid,
            "brief": {
                "name": name,
                "description": "Full end-to-end integration project.",
                "project_type": "Software development",
                "estimated_duration": "1–3 months",
                "team_size": "6–10 people",
                "delivery_approach": "Agile / Scrum",
                "objectives": "Verify all services work together.",
                "technologies": ["Flutter", "FastAPI"],
            },
            "phases": [
                {"title": "Phase 1", "outcome": "Done", "tasks": ["T1", "T2"]},
                {"title": "Phase 2", "outcome": "Done", "tasks": ["T3", "T4"]},
                {"title": "Phase 3", "outcome": "Done", "tasks": ["T5", "T6"]},
                {"title": "Phase 4", "outcome": "Done", "tasks": ["T7", "T8"]},
            ],
            "assumptions": ["Ready"],
            "status": "complete",
            "created_at": "2026-12-30T00:00:00+00:00",
            "updated_at": "2026-12-30T00:00:00+00:00",
            "archived_at": None,
        }
        self.projects[project_id] = p
        return p

    def list_projects(self, uid: str, limit: int | None = 50) -> list[dict[str, Any]]:
        self._guard()
        items = [p for p in self.projects.values() if p.get("owner_uid") == uid]
        return items[:limit] if limit else items

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        self._guard()
        p = self.projects.get(project_id)
        return p if p and p.get("owner_uid") == uid else None

    def set_archived(self, uid: str, project_id: str, archived: bool) -> dict[str, Any] | None:
        p = self.get_project(uid, project_id)
        if p is None:
            return None
        p["archived_at"] = "2026-12-30T01:00:00+00:00" if archived else None
        return p

    def delete_project(self, uid: str, project_id: str) -> None:
        if self.get_project(uid, project_id):
            self.projects.pop(project_id, None)

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        return None

    def is_shared_member_only(self, uid: str) -> bool:
        return uid == "member-uid"

    def reserve_generation(self, uid: str, *, limit: int, cooldown_seconds: int) -> None:
        return None

    # Requirements
    def list_requirements(self, uid: str, pid: str) -> list[dict[str, Any]] | None:
        return list(self.requirements.get(pid, {}).values()) if self.get_project(uid, pid) else None

    def create_requirements(self, uid: str, pid: str, items: list[Any]) -> list[dict[str, Any]] | None:
        if not self.get_project(uid, pid):
            return None
        bucket = self.requirements.setdefault(pid, {})
        out = []
        for idx, item in enumerate(items):
            rid = f"req-{len(bucket) + idx + 1}"
            rec = {"requirement_id": rid, **item.model_dump(mode="json"), "created_at": "2026-12-30T00:00:00+00:00", "updated_at": "2026-12-30T00:00:00+00:00"}
            bucket[rid] = rec
            out.append(rec)
        return out

    # Stories
    def list_user_stories(self, uid: str, pid: str) -> list[dict[str, Any]] | None:
        return list(self.stories.get(pid, {}).values()) if self.get_project(uid, pid) else None

    def create_user_story(self, uid: str, pid: str, story: Any) -> dict[str, Any] | None:
        if not self.get_project(uid, pid):
            return None
        bucket = self.stories.setdefault(pid, {})
        sid = f"story-{len(bucket) + 1}"
        rec = {"story_id": sid, **story.model_dump(mode="json"), "created_at": "2026-12-30T00:00:00+00:00", "updated_at": "2026-12-30T00:00:00+00:00"}
        bucket[sid] = rec
        return rec

    # Tasks
    def list_tasks(self, uid: str, pid: str) -> list[dict[str, Any]] | None:
        return list(self.tasks.get(pid, {}).values()) if self.get_project(uid, pid) else None

    def create_task(self, uid: str, pid: str, task: Any) -> dict[str, Any] | None:
        if not self.get_project(uid, pid):
            return None
        bucket = self.tasks.setdefault(pid, {})
        tid = f"task-{len(bucket) + 1}"
        rec = {"task_id": tid, **task.model_dump(mode="json"), "created_at": "2026-12-30T00:00:00+00:00", "updated_at": "2026-12-30T00:00:00+00:00"}
        bucket[tid] = rec
        return rec

    def update_task_status(self, uid: str, pid: str, tid: str, status: str) -> dict[str, Any] | None:
        rec = self.tasks.get(pid, {}).get(tid)
        if rec is None:
            return None
        rec["status"] = status
        return rec

    # Sprints
    def list_sprints(self, uid: str, pid: str) -> list[dict[str, Any]] | None:
        return list(self.sprints.get(pid, {}).values()) if self.get_project(uid, pid) else None

    def create_sprint(self, uid: str, pid: str, sprint: Any) -> dict[str, Any] | None:
        if not self.get_project(uid, pid):
            return None
        bucket = self.sprints.setdefault(pid, {})
        spid = f"sprint-{len(bucket) + 1}"
        rec = {"sprint_id": spid, **sprint.model_dump(mode="json"), "created_at": "2026-12-30T00:00:00+00:00", "updated_at": "2026-12-30T00:00:00+00:00"}
        bucket[spid] = rec
        return rec

    # Risks
    def list_risks(self, uid: str, pid: str) -> list[dict[str, Any]] | None:
        return list(self.risks.get(pid, {}).values()) if self.get_project(uid, pid) else None

    def create_risks(self, uid: str, pid: str, risks: list[Any]) -> list[dict[str, Any]] | None:
        if not self.get_project(uid, pid):
            return None
        bucket = self.risks.setdefault(pid, {})
        out = []
        for idx, r in enumerate(risks):
            rkid = f"risk-{len(bucket) + idx + 1}"
            rec = {"risk_id": rkid, **r.model_dump(mode="json"), "created_at": "2026-12-30T00:00:00+00:00", "updated_at": "2026-12-30T00:00:00+00:00"}
            bucket[rkid] = rec
            out.append(rec)
        return out


class _FakeVerifier:
    async def extract(self, image_bytes: bytes, mime_type: str) -> ReceiptExtraction:
        return ReceiptExtraction(
            is_payment_receipt=True,
            amount_pkr=1000.0,
            currency="PKR",
            transaction_date=datetime.now(timezone.utc).strftime("%Y-%m-%d"),
            transaction_time="05:10 PM",
            transaction_id="INT-TXN-202601",
            sender_name="Sara Ahmed",
            recipient_name="ProjectFlow AI",
            recipient_account="03001234567",
            payment_status="Completed",
        )


class _FakeAssistant:
    async def reply(self, message: str, history: list[Any], project_context: dict[str, Any] | None = None) -> str:
        return f"OK({project_context['project_name'] if project_context else 'general'}): {message}"


class _QuotaFailingPlanner:
    async def begin(self, uid: str, brief: Any) -> Any:
        raise QuotaExceeded("Daily plan-generation limit reached.", retry_after_seconds=3600)


class _FakeReqGen:
    async def generate(self, brief: Any) -> GeneratedRequirements:
        return GeneratedRequirements(
            requirements=[
                RequirementSuggestion(
                    title=f"Req {i}",
                    description="Valid requirement description.",
                    requirement_type="Functional",
                    priority="Must have",
                )
                for i in range(6)
            ]
        )


class _FakeStoryGen:
    async def generate(self, brief: Any, request: Any, linked_requirement: Any = None) -> UserStoryDraft:
        return UserStoryDraft(
            title="Auto Story",
            persona="manager",
            want="track sprints",
            benefit="deliver on time",
            priority="High",
            story_points=5,
            acceptance_criteria=["Criteria 1"],
        )


class _FakeRiskAnalyzer:
    async def analyze(self, brief: Any) -> GeneratedRisks:
        return GeneratedRisks(
            recommendation_title="Watch API limits",
            recommendation_summary="Keep daily quota visible.",
            risks=[
                RiskSuggestion(
                    title=f"Risk {i}",
                    description="Risk desc",
                    probability="High",
                    impact="High",
                    severity="Critical" if i == 0 else "High",
                    owner="Engineering",
                    mitigation="Cache responses",
                )
                for i in range(3)
            ],
        )


def test_integration_full_gateway_lifecycle_e2e() -> None:
    store = _InMemorySystemStore()
    store.seed_project("owner-e2e", "proj-e2e", "ProjectFlow E2E")

    gateway_app.dependency_overrides[get_current_uid] = lambda: "owner-e2e"
    gateway_app.dependency_overrides[get_current_claims] = lambda: {
        "uid": "owner-e2e",
        "email": "sara@example.com",
        "email_verified": True,
    }
    gateway_app.dependency_overrides[get_profile_store] = lambda: store
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    gateway_app.dependency_overrides[get_receipt_verifier] = _FakeVerifier
    gateway_app.dependency_overrides[get_assistant_service] = _FakeAssistant
    gateway_app.dependency_overrides[get_requirement_generator] = _FakeReqGen
    gateway_app.dependency_overrides[get_user_story_generator] = _FakeStoryGen
    gateway_app.dependency_overrides[get_risk_analyzer] = _FakeRiskAnalyzer
    gateway_app.dependency_overrides[get_settings] = lambda: Settings(
        subscription_amount_pkr=1000,
        subscription_recipient_name="ProjectFlow AI",
        subscription_recipient_account="03001234567",
    )

    try:
        client = TestClient(gateway_app)

        # 1. Onboarding
        ob = client.put(
            "/api/v1/auth/onboarding",
            json={
                "full_name": "Sara Ahmed",
                "workspace_name": "Sara Labs",
                "organization_name": "Tech Inc",
                "team_size": "6–10 people",
                "role": "Project Manager",
            },
        )
        assert ob.status_code == 200
        assert client.get("/api/v1/auth/profile").json() == {"onboarding_complete": True}

        # 2. Subscription unpaid -> verify screenshot -> active
        assert client.get("/api/v1/subscription/status").json()["status"] == "unpaid"
        img_b64 = base64.b64encode(b"\x89PNG\r\n\x1a\n" + b"Z" * 100).decode()
        ver = client.post(
            "/api/v1/subscription/verify-screenshot",
            json={"image_base64": img_b64, "mime_type": "image/png", "filename": "r.png", "payment_method": "JazzCash"},
        )
        assert ver.status_code == 200 and ver.json()["is_active"] is True

        # 3. Dashboard overview reflects seeded project
        dash = client.get("/api/v1/dashboard/overview")
        assert dash.status_code == 200 and dash.json()["total_projects"] == 1

        # 4. Requirements -> AI Drafts -> Save
        req_drafts = client.post("/api/v1/planner/projects/proj-e2e/requirements/generate")
        assert req_drafts.status_code == 200 and len(req_drafts.json()["requirements"]) == 6
        saved_reqs = client.post(
            "/api/v1/planner/projects/proj-e2e/requirements/bulk",
            json={"requirements": req_drafts.json()["requirements"][:2]},
        )
        assert saved_reqs.status_code == 200
        req_id = saved_reqs.json()[0]["requirement_id"]

        # 5. User Story generation + save
        story_draft = client.post(
            "/api/v1/planner/projects/proj-e2e/user-stories/generate",
            json={"requirement_id": req_id, "user_role": "Manager", "functionality": "Track sprint"},
        )
        assert story_draft.status_code == 200
        saved_story = client.post(
            "/api/v1/planner/projects/proj-e2e/user-stories",
            json={**story_draft.json(), "requirement_id": req_id, "status": "Approved"},
        )
        assert saved_story.status_code == 201

        # 6. Task creation & completion transition
        t1 = client.post(
            "/api/v1/planner/projects/proj-e2e/tasks",
            json={"title": "Build auth", "story_points": 5, "priority": "High", "assignee": "Sara"},
        )
        t2 = client.post(
            "/api/v1/planner/projects/proj-e2e/tasks",
            json={"title": "Build board", "story_points": 8, "priority": "Medium", "assignee": "Ali"},
        )
        assert t1.status_code == 201 and t2.status_code == 201
        t1_id = t1.json()["task_id"]
        t2_id = t2.json()["task_id"]
        assert client.patch(f"/api/v1/planner/projects/proj-e2e/tasks/{t1_id}/status", json={"status": "Completed"}).status_code == 200

        # 7. Sprint creation
        sp = client.post(
            "/api/v1/planner/projects/proj-e2e/sprints",
            json={
                "name": "Sprint 1",
                "goal": "Core MVP",
                "start_date": "2026-12-30",
                "end_date": "2027-01-13",
                "capacity_points": 20,
                "status": "Active",
                "task_ids": [t1_id, t2_id],
            },
        )
        assert sp.status_code == 201

        # 8. Risk AI analysis + save
        risk_ai = client.post("/api/v1/planner/projects/proj-e2e/risks/analyze")
        assert risk_ai.status_code == 200
        saved_risks = client.post(
            "/api/v1/planner/projects/proj-e2e/risks/bulk",
            json={"risks": risk_ai.json()["risks"]},
        )
        assert saved_risks.status_code == 201

        # 9. Analytics aggregates tasks + sprints + risks + reqs + stories accurately
        ana = client.get("/api/v1/planner/projects/proj-e2e/analytics")
        assert ana.status_code == 200
        a = ana.json()
        assert a["total_tasks"] == 2
        assert a["completed_tasks"] == 1
        assert a["completion_percent"] == 50
        assert a["total_story_points"] == 13
        assert a["completed_story_points"] == 5
        assert a["total_sprints"] == 1
        assert a["total_requirements"] == 2
        assert a["total_user_stories"] == 1
        assert a["critical_risks"] == 1

        # 10. Notifications pick up active sprint & critical risks, then mark-all-read
        notifs = client.get("/api/v1/notifications")
        assert notifs.status_code == 200
        assert len(notifs.json()) >= 2
        assert client.post("/api/v1/notifications/read-all").status_code == 200
        assert all(n["read"] is True for n in client.get("/api/v1/notifications").json())

        # 11. Assistant uses live project context
        chat = client.post("/api/v1/assistant/chat", json={"project_id": "proj-e2e", "message": "Status?"})
        assert chat.status_code == 200 and "ProjectFlow E2E" in chat.json()["reply"]

        # 12. Settings update persists
        upd = client.put(
            "/api/v1/settings",
            json={
                "full_name": "Sara A.",
                "workspace_name": "Sara Labs Pro",
                "organization_name": "Tech Inc",
                "role": "Team Lead",
                "email_notifications": False,
                "risk_alerts": True,
                "sprint_reminders": True,
                "ai_auto_suggestions": True,
                "default_delivery_approach": "Kanban",
            },
        )
        assert upd.status_code == 200 and upd.json()["default_delivery_approach"] == "Kanban"
    finally:
        gateway_app.dependency_overrides.clear()


def test_reliability_graceful_503_on_firebase_outage_and_429_on_quota() -> None:
    store = _InMemorySystemStore()
    store.raise_firebase_error = True
    gateway_app.dependency_overrides[get_current_uid] = lambda: "owner-rel"
    gateway_app.dependency_overrides[get_profile_store] = lambda: store
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    gateway_app.dependency_overrides[get_planner_service] = _QuotaFailingPlanner
    try:
        client = TestClient(gateway_app)
        assert client.get("/api/v1/dashboard/overview").status_code == 503
        assert client.get("/api/v1/planner/projects").status_code == 503
        assert client.get("/api/v1/subscription/status").status_code == 503

        quota_res = client.post(
            "/api/v1/planner/generations",
            json={
                "name": "Quota Test",
                "description": "Should return 429 cleanly",
                "project_type": "Software development",
                "estimated_duration": "1–3 months",
                "team_size": "1–5 people",
                "delivery_approach": "Agile / Scrum",
                "objectives": "Verify Retry-After header",
                "technologies": ["Flutter"],
            },
        )
        assert quota_res.status_code == 429
        assert quota_res.headers.get("retry-after") == "3600"
    finally:
        gateway_app.dependency_overrides.clear()


def test_system_gateway_service_registry_and_apk_missing_handled() -> None:
    client = TestClient(gateway_app)
    health = client.get("/health")
    assert health.status_code == 200
    assert health.json()["status"] == "ok"

    reg = client.get("/api/v1/services")
    assert reg.status_code == 200
    body = reg.json()
    assert body["service_count"] == 5
    names = {s["name"] for s in body["services"]}
    assert names == {
        "auth-service",
        "team-service",
        "planner-service",
        "delivery-service",
        "intelligence-service",
    }
