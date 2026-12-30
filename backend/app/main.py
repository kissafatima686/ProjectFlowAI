"""Compatibility entrypoint re-exporting the API Gateway and shared dependencies.

Run the unified gateway:
    uvicorn gateway.main:app --port 8000
Or run any microservice independently:
    uvicorn services.auth_service.main:app --port 8001
    uvicorn services.team_service.main:app --port 8002
    uvicorn services.planner_service.main:app --port 8003
    uvicorn services.delivery_service.main:app --port 8004
    uvicorn services.intelligence_service.main:app --port 8005
"""

from pathlib import Path
import sys

_BACKEND_ROOT = str(Path(__file__).resolve().parents[1])
if _BACKEND_ROOT not in sys.path:
    sys.path.insert(0, _BACKEND_ROOT)

from gateway.main import app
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

__all__ = [
    "app",
    "get_assistant_service",
    "get_planner_service",
    "get_profile_store",
    "get_project_store",
    "get_requirement_generator",
    "get_risk_analyzer",
    "get_user_story_generator",
    "get_workspace_store",
]
