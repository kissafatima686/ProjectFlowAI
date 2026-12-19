from fastapi.testclient import TestClient

from gateway.main import app as gateway_app
from services.auth_service.main import app as auth_app
from services.delivery_service.main import app as delivery_app
from services.intelligence_service.main import app as intelligence_app
from services.planner_service.main import app as planner_app
from services.team_service.main import app as team_app


def test_every_microservice_has_independent_health_endpoint() -> None:
    services = [
        (gateway_app, "api-gateway"),
        (auth_app, "auth-service"),
        (team_app, "team-service"),
        (planner_app, "planner-service"),
        (delivery_app, "delivery-service"),
        (intelligence_app, "intelligence-service"),
    ]
    for service_app, expected_name in services:
        response = TestClient(service_app).get("/health")
        assert response.status_code == 200
        assert response.json() == {"status": "ok", "service": expected_name}


def test_gateway_exposes_service_registry() -> None:
    response = TestClient(gateway_app).get("/api/v1/services")
    assert response.status_code == 200
    payload = response.json()
    assert payload["architecture"] == "microservices"
    assert payload["service_count"] == 5
    names = [item["name"] for item in payload["services"]]
    assert names == [
        "auth-service",
        "team-service",
        "planner-service",
        "delivery-service",
        "intelligence-service",
    ]
