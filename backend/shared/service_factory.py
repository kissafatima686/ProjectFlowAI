from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.settings import get_settings


def create_service_app(
    *,
    service_name: str,
    title: str,
    description: str,
    version: str = "1.0.0",
) -> FastAPI:
    settings = get_settings()
    service_app = FastAPI(
        title=title,
        description=description,
        version=version,
    )
    service_app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.allowed_origins(),
        allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$",
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept"],
    )

    @service_app.get("/health", tags=["Health"])
    async def health() -> dict[str, str]:
        return {"status": "ok", "service": service_name}

    return service_app
