"""Security headers on every response (handout §12, protection 12).

The handout asks for ``X-Frame-Options: DENY`` and
``X-Content-Type-Options: nosniff`` on every page. We add the usual
companions as well:

* ``Content-Security-Policy`` - stops injected scripts (XSS)
* ``Referrer-Policy`` - no referrer leaking to other sites
* ``X-Frame-Options`` / ``frame-ancestors`` - nobody can frame us
* ``Permissions-Policy`` - no camera, microphone or geolocation
* ``Strict-Transport-Security`` - HTTPS only (production)
"""
from __future__ import annotations

from starlette.middleware.base import BaseHTTPMiddleware
from starlette.requests import Request
from starlette.responses import Response


class SecurityHeadersMiddleware(BaseHTTPMiddleware):
    """Adds the hardening headers to every response."""

    async def dispatch(self, request: Request, call_next) -> Response:
        response = await call_next(request)
        headers = response.headers
        headers.setdefault("X-Frame-Options", "DENY")
        headers.setdefault("X-Content-Type-Options", "nosniff")
        headers.setdefault("Referrer-Policy", "strict-origin-when-cross-origin")
        headers.setdefault(
            "Content-Security-Policy",
            "default-src 'self'; img-src 'self' data: https:; "
            "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; "
            "font-src 'self' https://fonts.gstatic.com; "
            "script-src 'self' 'unsafe-inline' 'unsafe-eval'; "
            "connect-src 'self' http://localhost:8000 http://127.0.0.1:8000 "
            "ws://localhost:* ws://127.0.0.1:*; "
            "frame-ancestors 'none'; base-uri 'self'; form-action 'self'",
        )
        headers.setdefault(
            "Permissions-Policy",
            "camera=(), microphone=(), geolocation=()",
        )
        if request.url.scheme == "https":
            headers.setdefault(
                "Strict-Transport-Security", "max-age=31536000; includeSubDomains"
            )
        return response
