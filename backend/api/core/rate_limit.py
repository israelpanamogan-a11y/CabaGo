"""Rate limiting for abuse-prone endpoints (login, …).

Deployment decision (P6, Nov 4, 2026): **run a single uvicorn worker.**

The CabaGo API is deployed as one FastAPI process (`python run.py`,
which starts one uvicorn worker on port 8000). The in-process
`SlidingWindowLimiter` below — guarded by a `threading.Lock` so parallel
login attempts share one hit counter — is therefore correct and sufficient
for Cabadbaran-scale traffic. No Redis, no extra operational dependency,
no consistency pitfalls across processes.

Scaling out (multiple workers behind a load balancer) invalidates the
in-process hit counter: each worker would count its own hits and a
client could effectively multiply its allowance by the worker count.
When that day comes, swap `login_limiter` for the `RedisSlidingWindowLimiter`
below (Redis holds the shared counter) and run `python run_api.py --workers N`.
Install `redis` (`pip install redis`) and set `REDIS_URL` in `.env` first.
"""
from __future__ import annotations

import threading
import time
from collections import defaultdict, deque

from fastapi import Request

from .config import get_settings
from .exceptions import ApiError


class SlidingWindowLimiter:
    """In-process sliding-window rate limiter — correct for ONE worker.

    Thread-safe: parallel requests to the same (ip, endpoint) key share
    one deque of hit timestamps under ``_lock``.
    """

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
        """Clear all hit counters (used by tests between cases)."""
        with self._lock:
            self._hits.clear()


# --- optional Redis-backed alternative (single swap for multi-worker) -----

# class RedisSlidingWindowLimiter:
#     """Same interface as SlidingWindowLimiter, but counts live in Redis
#     so any number of workers share one counter per client+endpoint.
#
#     Swap in by replacing ``login_limiter`` below:
#
#         from .rate_limit import RedisSlidingWindowLimiter
#         login_limiter = RedisSlidingWindowLimiter(
#             settings.login_rate_limit_attempts,
#             settings.login_rate_limit_window_seconds,
#         )
#
#     Requires ``pip install redis`` and a running Redis at REDIS_URL.
#     """
#     def __init__(self, attempts: int, window_seconds: int, redis_url: str | None = None) -> None:
#         import redis  # type: ignore[import-not-found]
#         self.attempts = attempts
#         self.window = window_seconds
#         self._redis = redis.from_url(redis_url or "redis://localhost:6379/0")
#
#     def check(self, request: Request, extra: str = "") -> None:
#         if self.attempts <= 0:
#             return
#         key = f"ratelimit:{request.client.host if request.client else 'unknown'}:{extra.lower().strip()}"
#         now = time.time()
#         pipe = self._redis.pipeline()
#         pipe.zremrangebyscore(key, 0, now - self.window)
#         pipe.zcard(key)
#         pipe.zadd(key, {str(now): now})
#         pipe.expire(key, self.window)
#         _, count, _, _ = pipe.execute()
#         if count >= self.attempts:
#             raise ApiError(
#                 429,
#                 "Too many attempts. Please wait a moment and try again.",
#                 code="RATE_LIMITED",
#             )
#
#     def reset(self) -> None:
#         self._redis.flushdb()


settings = get_settings()
login_limiter = SlidingWindowLimiter(
    settings.login_rate_limit_attempts, settings.login_rate_limit_window_seconds
)
