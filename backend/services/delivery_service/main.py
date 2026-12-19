"""Standalone entrypoint for Agile Delivery Microservice (Port 8004)."""

from shared.service_factory import create_service_app
from .router import router

app = create_service_app(
    service_name="delivery-service",
    title="ProjectFlow Agile Delivery Service",
    description="Handles requirements (CRUD + AI), user stories (CRUD + AI), Kanban tasks, and sprints.",
)
app.include_router(router)
