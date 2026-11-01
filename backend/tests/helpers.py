"""Shared helpers for API tests."""
from __future__ import annotations

import uuid

TEST_PASSWORD = "Password123"
API = "/api/v1"


def auth(client, email: str, password: str = TEST_PASSWORD) -> dict[str, str]:
    response = client.post(
        f"{API}/auth/login", json={"email": email, "password": password}
    )
    assert response.status_code == 200, response.text
    return {"Authorization": f"Bearer {response.json()['tokens']['access_token']}"}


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
