"""Standalone entrypoint for AI Intelligence Microservice (Port 8005)."""

from shared.service_factory import create_service_app
from .router import router

app = create_service_app(
    service_name="intelligence-service",
    title="ProjectFlow AI Intelligence Service",
    description="Handles AI risk detection, risk management, and the context-aware AI Project Assistant.",
)
app.include_router(router)
