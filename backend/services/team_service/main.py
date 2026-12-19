"""Standalone entrypoint for Team & Workspace Microservice (Port 8002)."""

from shared.service_factory import create_service_app
from .router import router

app = create_service_app(
    service_name="team-service",
    title="ProjectFlow Team & Workspace Service",
    description="Handles multi-workspace switching, team members, and email invitations.",
)
app.include_router(router)
