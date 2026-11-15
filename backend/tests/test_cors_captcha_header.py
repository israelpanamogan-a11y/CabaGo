"""The CAPTCHA id must reach the browser.

A browser can only read a response header the server lists in CORS
``expose_headers``. The Flutter client needs ``X-Captcha-Id`` to send the
challenge back with the answer - when the header is hidden the client
sends an empty id and every log-in is refused with "Captcha is
required.".

The tests below send an ``Origin`` header so the CORS middleware answers
like it does in a real browser.
"""
from __future__ import annotations

from tests.helpers import API

CAPTCHA = f"{API}/auth/captcha"
ORIGIN = "http://127.0.0.1:9111"


def test_the_captcha_id_header_is_exposed_to_the_browser(client):
    """The header must be readable cross-origin."""
    response = client.get(CAPTCHA, headers={"Origin": ORIGIN})
    assert response.status_code == 200, response.text
    exposed = response.headers.get("access-control-expose-headers", "")
    assert "X-Captcha-Id" in exposed, (
        f"X-Captcha-Id is not exposed to the browser (exposed: {exposed!r})"
    )
    assert response.headers.get("x-captcha-id"), "the captcha id is missing"


def test_the_captcha_id_is_present_and_unique(client):
    """Every request gets its own id."""
    first = client.get(CAPTCHA, headers={"Origin": ORIGIN})
    second = client.get(CAPTCHA, headers={"Origin": ORIGIN})
    assert first.headers["x-captcha-id"]
    assert first.headers["x-captcha-id"] != second.headers["x-captcha-id"]


def test_the_request_id_header_is_still_exposed(client):
    """The other exposed header must not have been lost."""
    response = client.get(CAPTCHA, headers={"Origin": ORIGIN})
    exposed = response.headers.get("access-control-expose-headers", "")
    assert "X-Request-ID" in exposed
