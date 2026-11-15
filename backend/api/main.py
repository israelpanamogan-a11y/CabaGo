"""FastAPI application factory.

Run with:  python run.py  (from backend/)
Docs:      http://localhost:8000/docs  (disabled when ENV=production)
"""
from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from .core.config import get_settings
from .core.exceptions import register_exception_handlers
from .core.logging import configure_logging, register_logging_middleware
from .core.security_headers import SecurityHeadersMiddleware
from .routers import api_router
from .services import maintenance

DESCRIPTION = """
CabaGo REST API — Cabadbaran City food delivery.

The response shapes are byte-compatible with the original API contract so the
existing Flutter client keeps working. Errors always use:

```json
{"success": false, "error": {"status": 400, "message": "...", "code": "..."}}
```
"""


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Idempotent auto-cancel + rider alert loop (settings
    # .maintenance_interval_seconds; 0 disables — pytest sets it to 0).
    # Single worker assumption: run.py launches one uvicorn worker per port.
    maintenance.start_maintenance_loop(get_settings().maintenance_interval_seconds)
    yield


def create_app() -> FastAPI:
    configure_logging()
    settings = get_settings()

    app = FastAPI(
        title="CabaGo API",
        description=DESCRIPTION,
        version="1.0.0",
        docs_url=settings.docs_url,
        redoc_url=None,
        openapi_url=settings.openapi_url,
        lifespan=lifespan,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origin_list,
        # Development only: allow loopback origins on any port (flutter run
        # picks a random port each start). Returns None when ENV=production,
        # so production trusts only the explicit CORS_ORIGINS list above.
        allow_origin_regex=settings.cors_origin_regex,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PATCH", "PUT", "DELETE", "OPTIONS"],
        allow_headers=["*"],
        # The browser can only read a response header the server exposes.
        # X-Captcha-Id carries the id of the CAPTCHA the server is holding
        # the answer for - without it the Flutter client has nothing to
        # send back and every log-in is refused with "Captcha is
        # required.".
        expose_headers=["X-Request-ID", "X-Captcha-Id"],
        max_age=86400,
    )

    register_logging_middleware(app)
    register_exception_handlers(app)
    # Protection 12: hardening headers on every response.
    app.add_middleware(SecurityHeadersMiddleware)

    app.include_router(api_router, prefix=settings.api_prefix)

    @app.get(f"{settings.api_prefix}/health", tags=["health"])
    def health() -> dict:
        return {"status": "ok", "service": "cabago-api"}

    @app.get("/", include_in_schema=False)
    def root() -> dict:
        return {
            "service": "cabago-api",
            "docs": settings.docs_url or "disabled",
            "health": f"{settings.api_prefix}/health",
        }

    # Local uploads (logos, dish photos) served under the same /uploads
    # URL the Flutter client already expects.
    upload_folder = settings.upload_folder
    upload_folder.mkdir(parents=True, exist_ok=True)
    app.mount("/uploads", StaticFiles(directory=str(upload_folder)), name="uploads")

    return app
