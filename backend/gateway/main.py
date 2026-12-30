"""API Gateway (Port 8000) — Unified entrypoint composing all 5 microservices."""

import html
from pathlib import Path
from urllib.parse import quote

from fastapi import HTTPException, Request
from fastapi.responses import FileResponse, HTMLResponse, JSONResponse

from app.firebase import reference
from app.firebase_store import ProjectReadOnlyError
from app.settings import get_settings
from services.auth_service.router import router as auth_router
from services.delivery_service.router import router as delivery_router
from services.intelligence_service.router import router as intelligence_router
from services.planner_service.router import router as planner_router
from services.team_service.router import router as team_router
from shared.service_factory import create_service_app

SERVICE_REGISTRY = [
    {
        "name": "auth-service",
        "port": 8001,
        "entrypoint": "services.auth_service.main:app",
        "responsibilities": [
            "Onboarding & Profile (/api/v1/auth/*)",
            "User & Workspace Settings (/api/v1/settings)",
            "Notifications (/api/v1/notifications*)",
        ],
    },
    {
        "name": "team-service",
        "port": 8002,
        "entrypoint": "services.team_service.main:app",
        "responsibilities": [
            "Workspace Switching (/api/v1/team/active-workspace)",
            "Team Members (/api/v1/team/members/*)",
            "Invitations (/api/v1/team/invitations*)",
        ],
    },
    {
        "name": "planner-service",
        "port": 8003,
        "entrypoint": "services.planner_service.main:app",
        "responsibilities": [
            "AI Project Plan Streaming SSE (/api/v1/planner/generations)",
            "Projects CRUD & Resume (/api/v1/planner/projects*)",
            "Dashboard Overview (/api/v1/dashboard/overview)",
            "Project Analytics (/api/v1/planner/projects/{id}/analytics)",
        ],
    },
    {
        "name": "delivery-service",
        "port": 8004,
        "entrypoint": "services.delivery_service.main:app",
        "responsibilities": [
            "Requirements CRUD & AI Drafts",
            "User Stories CRUD & AI Generator",
            "Kanban Task Management",
            "Sprint Dashboard & Sprint Planning",
        ],
    },
    {
        "name": "intelligence-service",
        "port": 8005,
        "entrypoint": "services.intelligence_service.main:app",
        "responsibilities": [
            "Risks CRUD & AI Risk Detection",
            "Context-Aware AI Project Assistant (/api/v1/assistant/chat)",
        ],
    },
]

app = create_service_app(
    service_name="api-gateway",
    title="ProjectFlow AI — API Gateway",
    description=(
        "Unified API Gateway routing requests across the 5 ProjectFlow AI "
        "microservices (Auth, Team, Planner, Delivery, Intelligence)."
    ),
    version="1.0.0",
)

app.include_router(auth_router)
app.include_router(team_router)
app.include_router(planner_router)
app.include_router(delivery_router)
app.include_router(intelligence_router)


@app.exception_handler(ProjectReadOnlyError)
async def _handle_read_only_project(
    request: Request, exc: ProjectReadOnlyError
) -> JSONResponse:
    return JSONResponse(status_code=403, content={"detail": str(exc)})


@app.get("/join-project", response_class=HTMLResponse)
async def join_project_landing(invite: str = "", token: str = "") -> HTMLResponse:
    safe_invite = html.escape(invite)
    safe_token = html.escape(token)
    project_name = "ProjectFlow AI Project"
    status_msg = "One-time read-only project invite"
    expired = False
    if invite:
        import re as _re

        if _re.fullmatch(r"[A-Za-z0-9_-]{1,128}", invite):
            try:
                record = reference(f"/project_invites/{invite}", get_settings()).get()
                if isinstance(record, dict):
                    project_name = html.escape(str(record.get("project_name") or project_name))
                    if record.get("used") is True:
                        expired = True
                        status_msg = "This one-time invite link has already been used and is expired."
            except Exception:
                pass

    deep_link = f"projectflow://join-project?invite={quote(invite)}&token={quote(token)}"
    intent_url = (
        f"intent://join-project?invite={quote(invite)}&token={quote(token)}"
        "#Intent;scheme=projectflow;package=com.fyp.marginmate;end"
    )
    action_html = (
        '<p style="color:#f87171;font-weight:600;">Invite expired — ask the project manager for a new link.</p>'
        if expired
        else (
            f'<a href="{intent_url}" style="display:block;margin-top:18px;padding:14px 20px;'
            'background:linear-gradient(90deg,#8b5cf6,#6366f1);color:#fff;text-decoration:none;'
            'border-radius:10px;font-weight:700;font-size:15px;">1. Open App &amp; Join as Team Member</a>'
            '<a href="/download/projectflow-ai.apk" style="display:block;margin-top:12px;padding:13px 20px;'
            'background:#10b981;color:#fff;text-decoration:none;'
            'border-radius:10px;font-weight:700;font-size:14px;">Download ProjectFlow AI App (APK)</a>'
            f'<script>setTimeout(function(){{window.location.href="{intent_url}";}},600);</script>'
        )
    )
    body = f"""<!doctype html>
<html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Join {project_name}</title></head>
<body style="margin:0;background:#090b16;color:#f8fafc;font-family:system-ui,sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh;padding:20px;">
<div style="max-width:440px;width:100%;background:#171b30;border:1px solid #26304d;border-radius:16px;padding:28px;text-align:center;">
  <div style="color:#a78bfa;font-size:13px;font-weight:700;letter-spacing:1px;">PROJECTFLOW AI</div>
  <h1 style="margin:12px 0 8px;font-size:22px;">Join {project_name}</h1>
  <p style="color:#94a3b8;font-size:14px;line-height:1.5;">{status_msg}</p>
  {action_html}
  <p style="color:#64748b;font-size:12px;margin-top:20px;">New user? Download &amp; install the APK above, then tap "Open App &amp; Join" (or paste this link during Profile Setup / Team Members):</p>
  <input readonly value="{deep_link}" onclick="this.select()" style="width:100%;box-sizing:border-box;padding:10px;border-radius:8px;border:1px solid #26304d;background:#090b16;color:#cbd5e1;font-size:12px;"/>
</div></body></html>"""
    return HTMLResponse(content=body)


@app.get("/download/projectflow-ai.apk")
async def download_projectflow_apk() -> FileResponse:
    apk_path = (
        Path(__file__).resolve().parents[2]
        / "build"
        / "app"
        / "outputs"
        / "flutter-apk"
        / "app-release.apk"
    )
    if not apk_path.is_file():
        raise HTTPException(status_code=404, detail="APK file is not built yet.")
    return FileResponse(
        path=apk_path,
        media_type="application/vnd.android.package-archive",
        filename="ProjectFlow-AI.apk",
    )


@app.get("/", tags=["Gateway"])
async def root() -> dict[str, object]:
    """Lightweight root endpoint confirming the ProjectFlow AI API Gateway is live."""
    return {
        "service": "projectflow-api-gateway",
        "status": "ok",
        "health": "/health",
        "services": "/api/v1/services",
        "docs": "/docs",
    }


@app.get("/api/v1/services", tags=["Gateway"])
async def list_services() -> dict[str, object]:
    """Service discovery registry listing all microservices behind the gateway."""
    return {
        "architecture": "microservices",
        "gateway": "projectflow-api-gateway",
        "service_count": len(SERVICE_REGISTRY),
        "services": SERVICE_REGISTRY,
    }
