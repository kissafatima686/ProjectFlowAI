"""API Gateway (Port 8000) — Unified entrypoint composing all 5 microservices."""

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


@app.get("/api/v1/services", tags=["Gateway"])
async def list_services() -> dict[str, object]:
    """Service discovery registry listing all microservices behind the gateway."""
    return {
        "architecture": "microservices",
        "gateway": "projectflow-api-gateway",
        "service_count": len(SERVICE_REGISTRY),
        "services": SERVICE_REGISTRY,
    }
