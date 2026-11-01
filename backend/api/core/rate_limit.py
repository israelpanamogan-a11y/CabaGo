"""Tiny in-process rate limiter for abuse-prone endpoints.

Good enough for a single-process dev/small deployment. Replace with Redis
when the API runs behind multiple workers.
"""
from __future__ import annotations

import threading
import time
from collections import defaultdict, deque

from fastapi import Request

from .config import get_settings
from .exceptions import ApiError


class SlidingWindowLimiter:
    def __init__(self, attempts: int, window_seconds: int) -> None:
        self.attempts = attempts
        self.window = window_seconds
        self._hits: dict[str, deque[float]] = defaultdict(deque)
        self._lock = threading.Lock()

    def _client_key(self, request: Request, extra: str = "") -> str:
        client = request.client.host if request.client else "unknown"
        return f"{client}:{extra.lower().strip()}"

    def check(self, request: Request, extra: str = "") -> None:
        if self.attempts <= 0:
            return
        key = self._client_key(request, extra)
        now = time.monotonic()
        with self._lock:
            hits = self._hits[key]
            while hits and now - hits[0] > self.window:
                hits.popleft()
            if len(hits) >= self.attempts:
                retry = int(self.window - (now - hits[0])) + 1
                raise ApiError(
                    429,
                    "Too many attempts. Please wait a moment and try again.",
                    code="RATE_LIMITED",
                )
            hits.append(now)

    def reset(self) -> None:
        with self._lock:
            self._hits.clear()


settings = get_settings()
login_limiter = SlidingWindowLimiter(
    settings.login_rate_limit_attempts, settings.login_rate_limit_window_seconds
)
