"""Server-side CAPTCHA store (handout §7).

The answer never leaves the server: the client receives a PNG and an id,
and sends the id + the typed answer back. Deleting the widget in the
browser changes nothing - the server still checks the answer it kept.

The store is in-process, which is correct for the single-worker
deployment this project documents (the same reasoning as the login
rate limiter). Restarting the API invalidates outstanding CAPTCHAs,
which is harmless.
"""
from __future__ import annotations

import secrets
import threading
import time
from dataclasses import dataclass

from ..core.captcha import CAPTCHA_EXPIRY_SECONDS, new_code, render_png


@dataclass
class _Entry:
    code: str
    expires_at: float
    used: bool = False


class CaptchaStore:
    """Short-lived, single-use CAPTCHA answers keyed by an opaque id."""

    def __init__(self, ttl_seconds: int = CAPTCHA_EXPIRY_SECONDS) -> None:
        self.ttl = ttl_seconds
        self._entries: dict[str, _Entry] = {}
        self._lock = threading.Lock()

    def issue(self) -> tuple[str, str, bytes]:
        """Create a CAPTCHA. Returns ``(id, code, png_bytes)``."""
        code = new_code()
        captcha_id = secrets.token_urlsafe(24)
        with self._lock:
            self._purge()
            self._entries[captcha_id] = _Entry(
                code=code, expires_at=time.monotonic() + self.ttl
            )
        return captcha_id, code, render_png(code)

    def check(self, captcha_id: str | None, answer: str | None) -> bool:
        """Consume a CAPTCHA. True when the answer matches."""
        if not captcha_id or not answer:
            return False
        with self._lock:
            self._purge()
            entry = self._entries.get(captcha_id)
            if entry is None or entry.used:
                return False
            if entry.expires_at < time.monotonic():
                self._entries.pop(captcha_id, None)
                return False
            entry.used = True  # single use - a new image after every attempt
            return entry.code.strip().lower() == answer.strip().lower()

    def _purge(self) -> None:
        now = time.monotonic()
        for key in [
            key
            for key, entry in self._entries.items()
            if entry.expires_at < now
        ]:
            self._entries.pop(key, None)

    def reset(self) -> None:
        with self._lock:
            self._entries.clear()


#: The store the API uses.
captcha_store = CaptchaStore()
