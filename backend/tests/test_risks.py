from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.main import app, get_project_store, get_risk_analyzer
from app.schemas import GeneratedRisks, RiskSuggestion


class FakeRiskStore:
    def __init__(self) -> None:
        self.projects = {
            "project-1": {
                "project_id": "project-1",
                "brief": {
                    "name": "Inventory Platform",
                    "description": "Track inventory across locations.",
                    "project_type": "Software development",
                    "estimated_duration": "1–3 months",
                    "team_size": "1–5 people",
                    "delivery_approach": "Agile / Scrum",
                    "objectives": "Reduce stock errors.",
                    "technologies": ["Flutter"],
                },
            }
        }
        self.risks: dict[str, dict[str, Any]] = {}
        self.quota_calls: list[str] = []

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self.projects.get(project_id)

    def list_risks(
        self, uid: str, project_id: str
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        return list(self.risks.values())

    def create_risks(
        self, uid: str, project_id: str, risks: list[Any]
    ) -> list[dict[str, Any]] | None:
        if project_id not in self.projects:
            return None
        result = []
        for index, risk in enumerate(risks):
            risk_id = f"risk-{len(self.risks) + index + 1}"
            record = {
                "risk_id": risk_id,
                **risk.model_dump(mode="json"),
                "created_at": "2026-12-19T00:00:00+00:00",
                "updated_at": "2026-12-19T00:00:00+00:00",
            }
            self.risks[risk_id] = record
            result.append(record)
        return result

    def update_risk(
        self, uid: str, project_id: str, risk_id: str, risk: Any
    ) -> dict[str, Any] | None:
        if project_id not in self.projects or risk_id not in self.risks:
            return None
        record = {
            "risk_id": risk_id,
            **risk.model_dump(mode="json"),
            "created_at": self.risks[risk_id]["created_at"],
            "updated_at": "2026-12-19T01:00:00+00:00",
        }
        self.risks[risk_id] = record
        return record

    def delete_risk(self, uid: str, project_id: str, risk_id: str) -> bool:
        if project_id not in self.projects:
            return False
        return self.risks.pop(risk_id, None) is not None

    def reserve_generation(
        self, uid: str, *, limit: int, cooldown_seconds: int
    ) -> None:
        self.quota_calls.append(uid)

    def require_owner_or_manager(self, uid: str, project_id: str) -> None:
        return None


class FakeRiskAnalyzer:
    async def analyze(self, brief: Any) -> GeneratedRisks:
        assert brief.name == "Inventory Platform"
        return GeneratedRisks(
            recommendation_title="Address offline sync first",
            recommendation_summary="Run a sync conflict spike before building mobile screens.",
            risks=[
                RiskSuggestion(
                    title=f"Risk {index}",
                    description="Potential delivery impact on sprint scope.",
                    probability="High",
                    impact="High",
                    severity="Critical" if index == 0 else "High",
                    owner="Engineering",
                    mitigation="Schedule an architecture spike.",
                )
                for index in range(3)
            ],
        )


def _overrides(store: FakeRiskStore) -> None:
    app.dependency_overrides[get_current_uid] = lambda: "firebase-user-1"
    app.dependency_overrides[get_project_store] = lambda: store
    app.dependency_overrides[get_risk_analyzer] = FakeRiskAnalyzer


def test_risks_crud_is_scoped_to_project_and_user() -> None:
    store = FakeRiskStore()
    _overrides(store)
    try:
        client = TestClient(app)
        created = client.post(
            "/api/v1/planner/projects/project-1/risks/bulk",
            json={
                "risks": [
                    {
                        "title": "Offline sync complexity",
                        "description": "Data conflicts could affect reliability.",
                        "probability": "High",
                        "impact": "High",
                        "severity": "Critical",
                        "owner": "Engineering",
                        "mitigation": "Build conflict resolution tests.",
                    }
                ]
            },
        )
        risk_id = created.json()[0]["risk_id"]
        listed = client.get("/api/v1/planner/projects/project-1/risks")
        updated = client.put(
            f"/api/v1/planner/projects/project-1/risks/{risk_id}",
            json={
                "title": "Offline sync complexity",
                "description": "Mitigated with CRDT merge.",
                "probability": "Medium",
                "impact": "High",
                "severity": "High",
                "owner": "Engineering",
                "mitigation": "CRDT merge tested.",
                "status": "Mitigating",
            },
        )
        deleted = client.delete(
            f"/api/v1/planner/projects/project-1/risks/{risk_id}"
        )
    finally:
        app.dependency_overrides.clear()

    assert created.status_code == 201
    assert created.json()[0]["status"] == "Open"
    assert listed.status_code == 200
    assert listed.json()[0]["title"] == "Offline sync complexity"
    assert updated.status_code == 200
    assert updated.json()["status"] == "Mitigating"
    assert deleted.status_code == 200
    assert deleted.json() == {"status": "deleted", "risk_id": risk_id}


def test_ai_risk_analysis_returns_recommendations_and_reserves_quota() -> None:
    store = FakeRiskStore()
    _overrides(store)
    try:
        response = TestClient(app).post(
            "/api/v1/planner/projects/project-1/risks/analyze"
        )
    finally:
        app.dependency_overrides.clear()

    assert response.status_code == 200
    assert response.json()["recommendation_title"] == "Address offline sync first"
    assert len(response.json()["risks"]) == 3
    assert store.risks == {}
    assert store.quota_calls == ["firebase-user-1"]


def test_risks_routes_hide_missing_projects_and_invalid_ids() -> None:
    store = FakeRiskStore()
    _overrides(store)
    try:
        client = TestClient(app)
        missing = client.get("/api/v1/planner/projects/missing/risks")
        missing_analyze = client.post(
            "/api/v1/planner/projects/missing/risks/analyze"
        )
        invalid = client.get("/api/v1/planner/projects/bad%23id/risks")
    finally:
        app.dependency_overrides.clear()

    assert missing.status_code == 404
    assert missing_analyze.status_code == 404
    assert invalid.status_code == 404
