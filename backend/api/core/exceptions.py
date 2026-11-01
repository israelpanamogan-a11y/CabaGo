"""Consistent API errors.

Every error response keeps the envelope the Flutter client already
understands:

    {"success": false,
     "error": {"status": 400, "message": "...", "code": "...?", "errors": {...}?}}
"""
from __future__ import annotations

import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

log = logging.getLogger("cabago.api")

_HTTP_MESSAGES = {
    400: "Malformed request.",
    401: "Authentication required.",
    403: "You don't have permission to do that.",
    404: "Resource not found.",
    405: "Method not allowed for this endpoint.",
    429: "Too many requests. Please slow down.",
}


class ApiError(Exception):
    """Raised anywhere in services/routers; handlers turn it into JSON."""

    def __init__(
        self,
        status_code: int,
        message: str,
        errors: dict | None = None,
        code: str | None = None,
    ) -> None:
        super().__init__(message)
        self.status_code = status_code
        self.message = message
        self.errors = errors
        self.code = code


def error_payload(
    status: int,
    message: str,
    errors: dict | None = None,
    code: str | None = None,
) -> dict:
    err: dict = {"status": status, "message": message}
    if code:
        err["code"] = code
    if errors:
        err["errors"] = errors
    return {"success": False, "error": err}


def _field_errors(raw: list[dict]) -> dict[str, list[str]]:
    """Pydantic errors -> {field: [messages]} (same shape as marshmallow)."""
    out: dict[str, list[str]] = {}
    for item in raw:
        loc = [part for part in item.get("loc", ()) if part not in ("body", "query", "path")]
        field = ".".join(str(part) for part in loc) or "body"
        out.setdefault(field, []).append(item.get("msg", "Invalid value."))
    return out


def register_exception_handlers(app: FastAPI) -> None:
    @app.exception_handler(ApiError)
    async def handle_api_error(_: Request, exc: ApiError) -> JSONResponse:
        return JSONResponse(
            status_code=exc.status_code,
            content=error_payload(exc.status_code, exc.message, exc.errors, exc.code),
        )

    @app.exception_handler(RequestValidationError)
    async def handle_validation(_: Request, exc: RequestValidationError) -> JSONResponse:
        errors = _field_errors(exc.errors())
        return JSONResponse(
            status_code=400,
            content=error_payload(
                400,
                "Please fix the highlighted fields.",
                errors,
                "VALIDATION",
            ),
        )

    @app.exception_handler(StarletteHTTPException)
    async def handle_http(_: Request, exc: StarletteHTTPException) -> JSONResponse:
        status = exc.status_code
        message = _HTTP_MESSAGES.get(status, "Request failed.")
        return JSONResponse(
            status_code=status, content=error_payload(status, message)
        )

    @app.exception_handler(Exception)
    async def handle_unexpected(request: Request, exc: Exception) -> JSONResponse:
        log.exception("Unhandled error on %s %s", request.method, request.url.path)
        return JSONResponse(
            status_code=500,
            content=error_payload(
                500, "Something went wrong on our side. Please try again."
            ),
        )
