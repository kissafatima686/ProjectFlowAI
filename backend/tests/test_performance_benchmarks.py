"""Performance & Concurrency Benchmark Suite for ProjectFlow AI Backend."""

import concurrent.futures
import statistics
import time
from datetime import datetime, timezone
from typing import Any

from fastapi.testclient import TestClient

from app.auth import get_current_uid
from app.gemini_receipt import evaluate_receipt
from app.schemas import ReceiptExtraction
from app.settings import Settings
from app.stream_parser import PhaseStreamParser
from gateway.main import app as gateway_app
from shared.dependencies import get_project_store


def _percentile(samples: list[float], p: float) -> float:
    ordered = sorted(samples)
    idx = min(len(ordered) - 1, max(0, int(round((p / 100.0) * (len(ordered) - 1)))))
    return ordered[idx]


class _PerfProjectStore:
    def __init__(self, n_projects: int = 200, n_tasks: int = 500, n_sprints: int = 20, n_risks: int = 100) -> None:
        self.projects = [
            {
                "project_id": f"proj-{i}",
                "brief": {"name": f"Project {i}"},
                "status": "complete" if i % 3 == 0 else "incomplete",
                "phases": [{"title": "P1", "outcome": "O", "tasks": ["A", "B"]}] * ((i % 4) + 1),
                "updated_at": "2026-12-30T10:00:00+00:00",
                "archived_at": "2026-12-30T10:00:00+00:00" if i % 10 == 0 else None,
            }
            for i in range(n_projects)
        ]
        self.tasks = [
            {
                "task_id": f"t-{i}",
                "title": f"Task {i}",
                "status": "Completed" if i % 2 == 0 else "To Do",
                "story_points": (i % 8) + 1,
                "assignee": f"Dev {i % 6}",
            }
            for i in range(n_tasks)
        ]
        self.sprints = [
            {
                "sprint_id": f"s-{i}",
                "name": f"Sprint {i}",
                "status": "Completed",
                "capacity_points": 60,
                "task_ids": [f"t-{j}" for j in range(i * 10, min(n_tasks, i * 10 + 10))],
            }
            for i in range(n_sprints)
        ]
        self.risks = [
            {
                "risk_id": f"r-{i}",
                "severity": "Critical" if i % 25 == 0 else ("High" if i % 5 == 0 else "Medium"),
                "status": "Resolved" if i % 4 == 0 else "Open",
            }
            for i in range(n_risks)
        ]

    def list_projects(self, uid: str, limit: int | None = 50) -> list[dict[str, Any]]:
        return self.projects[:limit] if limit else self.projects

    def get_project(self, uid: str, project_id: str) -> dict[str, Any] | None:
        return self.projects[0]

    def list_tasks(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return self.tasks

    def list_sprints(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return self.sprints

    def list_risks(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return self.risks

    def list_requirements(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [{"requirement_id": f"req-{i}"} for i in range(50)]

    def list_user_stories(self, uid: str, project_id: str) -> list[dict[str, Any]]:
        return [{"story_id": f"st-{i}"} for i in range(40)]


def test_perf_health_and_registry_latency() -> None:
    client = TestClient(gateway_app)
    samples_ms: list[float] = []
    for _ in range(50):
        t0 = time.perf_counter()
        res = client.get("/health")
        samples_ms.append((time.perf_counter() - t0) * 1000.0)
        assert res.status_code == 200
    avg_ms = statistics.mean(samples_ms)
    p95_ms = _percentile(samples_ms, 95)
    print(f"\n[PERF] GET /health (50 req): avg={avg_ms:.2f}ms, p95={p95_ms:.2f}ms, max={max(samples_ms):.2f}ms")
    assert p95_ms < 50.0


def test_perf_dashboard_and_analytics_large_dataset() -> None:
    store = _PerfProjectStore(n_projects=200, n_tasks=500, n_sprints=20, n_risks=100)
    gateway_app.dependency_overrides[get_current_uid] = lambda: "perf-user"
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    try:
        client = TestClient(gateway_app)
        dash_ms = []
        for _ in range(25):
            t0 = time.perf_counter()
            r = client.get("/api/v1/dashboard/overview")
            dash_ms.append((time.perf_counter() - t0) * 1000.0)
            assert r.status_code == 200 and r.json()["total_projects"] == 200

        ana_ms = []
        for _ in range(25):
            t0 = time.perf_counter()
            r = client.get("/api/v1/planner/projects/proj-0/analytics")
            ana_ms.append((time.perf_counter() - t0) * 1000.0)
            assert r.status_code == 200 and r.json()["total_tasks"] == 500

        print(f"[PERF] Dashboard (200 projects): avg={statistics.mean(dash_ms):.2f}ms, p95={_percentile(dash_ms, 95):.2f}ms")
        print(f"[PERF] Analytics (500 tasks, 20 sprints, 100 risks): avg={statistics.mean(ana_ms):.2f}ms, p95={_percentile(ana_ms, 95):.2f}ms")
        assert _percentile(dash_ms, 95) < 100.0
        assert _percentile(ana_ms, 95) < 150.0
    finally:
        gateway_app.dependency_overrides.clear()


def test_perf_receipt_evaluator_and_stream_parser_throughput() -> None:
    settings = Settings(
        subscription_amount_pkr=1000,
        subscription_recipient_name="ProjectFlow AI",
        subscription_recipient_account="03001234567",
    )
    extraction = ReceiptExtraction(
        is_payment_receipt=True,
        amount_pkr=1000.0,
        currency="PKR",
        transaction_date=datetime.now(timezone.utc).strftime("%Y-%m-%d"),
        transaction_time="03:15 PM",
        transaction_id="PERF-99887766",
        sender_name="Ali",
        recipient_name="ProjectFlow AI",
        recipient_account="03001234567",
        payment_status="Successful",
    )
    t0 = time.perf_counter()
    for _ in range(1000):
        ok, _, _ = evaluate_receipt(extraction, settings, is_duplicate_txn=False)
        assert ok is True
    eval_total_ms = (time.perf_counter() - t0) * 1000.0

    # Incremental SSE phase parser across 1-character chunks
    payload = (
        '{"phases":['
        '{"title":"P1","outcome":"O1","tasks":["T1","T2"]},'
        '{"title":"P2","outcome":"O2","tasks":["T3","T4"]},'
        '{"title":"P3","outcome":"O3","tasks":["T5","T6"]},'
        '{"title":"P4","outcome":"O4","tasks":["T7","T8"]}'
        '],"assumptions":["A1"]}'
    )
    t1 = time.perf_counter()
    for _ in range(100):
        parser = PhaseStreamParser()
        emitted = []
        for ch in payload:
            emitted.extend(parser.feed(ch))
        assert len(emitted) == 4
    parse_total_ms = (time.perf_counter() - t1) * 1000.0

    print(f"[PERF] Receipt evaluator (1,000 runs): {eval_total_ms:.2f}ms ({eval_total_ms / 1000:.4f}ms/eval)")
    print(f"[PERF] SSE PhaseStreamParser (100x char-by-char): {parse_total_ms:.2f}ms ({parse_total_ms / 100:.2f}ms/stream)")
    assert eval_total_ms < 500.0
    assert parse_total_ms < 1000.0


def test_perf_concurrent_gateway_requests() -> None:
    store = _PerfProjectStore(n_projects=100, n_tasks=200, n_sprints=10, n_risks=40)
    gateway_app.dependency_overrides[get_current_uid] = lambda: "conc-user"
    gateway_app.dependency_overrides[get_project_store] = lambda: store
    try:
        client = TestClient(gateway_app)

        def _hit(i: int) -> tuple[int, float]:
            t0 = time.perf_counter()
            path = "/health" if i % 3 == 0 else ("/api/v1/dashboard/overview" if i % 3 == 1 else "/api/v1/services")
            r = client.get(path)
            return r.status_code, (time.perf_counter() - t0) * 1000.0

        t_start = time.perf_counter()
        with concurrent.futures.ThreadPoolExecutor(max_workers=12) as pool:
            results = list(pool.map(_hit, range(120)))
        wall_s = time.perf_counter() - t_start

        codes = [c for c, _ in results]
        lats = [ms for _, ms in results]
        throughput = len(results) / wall_s
        print(
            f"[PERF] Concurrent stress (120 req, 12 workers): "
            f"200s={codes.count(200)}/{len(codes)}, throughput={throughput:.1f} req/s, "
            f"avg={statistics.mean(lats):.2f}ms, p95={_percentile(lats, 95):.2f}ms"
        )
        assert all(c == 200 for c in codes)
        assert throughput > 30.0
    finally:
        gateway_app.dependency_overrides.clear()
