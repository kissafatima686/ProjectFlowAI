"""Standalone entrypoint for Planner, Dashboard & Analytics Microservice (Port 8003)."""

from shared.service_factory import create_service_app
from .router import router

app = create_service_app(
    service_name="planner-service",
    title="ProjectFlow Planner & Analytics Service",
    description="Handles AI project plan streaming (SSE), project CRUD, dashboard overview, and analytics.",
)
app.include_router(router)
