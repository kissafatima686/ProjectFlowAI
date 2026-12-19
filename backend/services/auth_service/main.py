"""Standalone entrypoint for Auth & Preferences Microservice (Port 8001)."""

from shared.service_factory import create_service_app
from .router import router

app = create_service_app(
    service_name="auth-service",
    title="ProjectFlow Auth & Preferences Service",
    description="Handles user onboarding profiles, workspace settings, and notifications.",
)
app.include_router(router)
