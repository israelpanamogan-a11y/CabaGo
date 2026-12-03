"""Shared helpers for API tests."""
from __future__ import annotations

import re
import shutil
import uuid
from pathlib import Path

TEST_PASSWORD = "Password123!"
API = "/api/v1"

#: Where the email service drops messages when no SMTP server is
#: configured. The tests read the OTP from here - exactly like a user
#: reads it from their inbox.
OUTBOX = Path(__file__).resolve().parents[1] / "outbox"


def captcha() -> tuple[str, str]:
    """A CAPTCHA id + answer.

    The answer never leaves the server, so the test asks the same
    in-process store the API uses.
    """
    from api.services.captcha_service import captcha_store

    captcha_id, code, _png = captcha_store.issue()
    return captcha_id, code


def read_otp(email: str, subject_contains: str) -> str:
    """The 6-digit code from the most recent email to ``email``."""
    safe = "".join(ch for ch in email if ch.isalnum() or ch in "._-")
    candidates = sorted(
        OUTBOX.glob(f"{safe}__*{subject_contains}*.txt"),
        key=lambda path: path.stat().st_mtime,
        reverse=True,
    )
    assert candidates, f"no email for {email} matching {subject_contains}"
    text = candidates[0].read_text(encoding="utf-8")
    match = re.search(r"\b(\d{6})\b", text)
    assert match, f"no 6-digit code in {candidates[0]}"
    return match.group(1)


def auth(client, email: str, password: str = TEST_PASSWORD) -> dict[str, str]:
    """Sign in the way a real user does.

    The customer and restaurant roles finish with the emailed OTP; the
    admin and rider roles get their tokens straight from the password
    step, because no code is issued for them.
    """
    captcha_id, code = captcha()
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": email,
            "password": password,
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()

    if "tokens" in body:            # role skips the OTP (admin, rider)
        return {"Authorization": f"Bearer {body['tokens']['access_token']}"}

    otp = read_otp(email, "log-in_code")
    verified = client.post(
        f"{API}/auth/login/verify", json={"username": email, "code": otp}
    )
    assert verified.status_code == 200, verified.text
    return {
        "Authorization": f"Bearer {verified.json()['tokens']['access_token']}"
    }


def clean_outbox() -> None:
    """Remove the emails a test produced so the next one starts clean."""
    if OUTBOX.exists():
        shutil.rmtree(OUTBOX, ignore_errors=True)


def make_address(
    client, headers: dict[str, str], barangay: str = "Poblacion 1"
) -> int:
    response = client.post(
        f"{API}/addresses",
        headers=headers,
        json={
            "label": "Home",
            "street": "123 Main St",
            "barangay": barangay,
            "is_default": True,
        },
    )
    assert response.status_code == 201, response.text
    return response.json()["address"]["id"]


def add_to_cart(
    client,
    headers: dict[str, str],
    menu_item_id: int,
    quantity: int = 1,
    confirm_replace: bool = False,
):
    return client.post(
        f"{API}/cart/items",
        headers=headers,
        json={
            "menu_item_id": menu_item_id,
            "quantity": quantity,
            "confirm_replace": confirm_replace,
        },
    )


def idem_headers(headers: dict[str, str], key: str | None = None) -> dict[str, str]:
    return {**headers, "Idempotency-Key": key or uuid.uuid4().hex}


def place_order(
    client,
    headers: dict[str, str],
    address_id: int,
    key: str | None = None,
    **overrides,
):
    body = {"address_id": address_id, "payment_method": "cod"}
    body.update(overrides)
    return client.post(
        f"{API}/orders", headers=idem_headers(headers, key), json=body
    )


def set_status(client, headers: dict[str, str], order_id: int, status: str):
    return client.patch(
        f"{API}/orders/{order_id}/status", headers=headers, json={"status": status}
    )


def create_order(client, headers: dict[str, str], menu_item_id: int, quantity: int = 1):
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, menu_item_id, quantity)
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    assert placed.status_code == 201, placed.text
    return placed.json()["order"]
