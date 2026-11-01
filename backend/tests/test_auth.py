"""Auth: registration, login, refresh, profile, rate limiting, role gates."""
from __future__ import annotations

from tests.helpers import API, TEST_PASSWORD, auth

REGISTER = {
    "full_name": "New Customer",
    "email": "new@test.ph",
    "phone": "09171234567",
    "password": "Password123",
    "confirm_password": "Password123",
}


def test_register_creates_customer_with_tokens(client, seed):
    response = client.post(f"{API}/auth/register", json=REGISTER)
    assert response.status_code == 201, response.text
    body = response.json()
    assert body["user"]["email"] == "new@test.ph"
    assert body["user"]["role"] == "customer"
    assert body["user"]["phone"] == "+639171234567"
    assert body["tokens"]["access_token"]
    assert body["tokens"]["refresh_token"]
    assert body["tokens"]["token_type"] == "bearer"

    # The new credentials work immediately.
    login = client.post(
        f"{API}/auth/login",
        json={"email": "new@test.ph", "password": "Password123"},
    )
    assert login.status_code == 200
    assert login.json()["user"]["role"] == "customer"


def test_register_with_address_in_cabadbaran(client, seed):
    response = client.post(
        f"{API}/auth/register",
        json={
            **REGISTER,
            "email": "withaddr@test.ph",
            "address": "9 Rizal St",
            "barangay": "Poblacion 1",
        },
    )
    assert response.status_code == 201, response.text
    headers = {
        "Authorization": f"Bearer {response.json()['tokens']['access_token']}"
    }
    me = client.get(f"{API}/users/me", headers=headers).json()
    assert len(me["addresses"]) == 1
    assert me["addresses"][0]["barangay"] == "Poblacion 1"
    assert me["addresses"][0]["city"] == "Cabadbaran City"


def test_register_rejects_address_outside_cabadbaran(client, seed):
    response = client.post(
        f"{API}/auth/register",
        json={
            **REGISTER,
            "email": "outside@test.ph",
            "address": "Somewhere else",
            "barangay": "Compostela",
        },
    )
    assert response.status_code == 400
    body = response.json()
    assert body["success"] is False
    assert body["error"]["code"] == "OUTSIDE_DELIVERY_AREA"


def test_register_duplicate_email(client, seed):
    response = client.post(
        f"{API}/auth/register", json={**REGISTER, "email": "customer@test.ph"}
    )
    assert response.status_code == 409
    assert response.json()["error"]["code"] == "EMAIL_TAKEN"


def test_register_password_mismatch_and_weak_password(client, seed):
    mismatch = client.post(
        f"{API}/auth/register",
        json={**REGISTER, "email": "mismatch@test.ph", "confirm_password": "Password124"},
    )
    assert mismatch.status_code == 400
    assert "confirm_password" in mismatch.json()["error"]["errors"]

    weak = client.post(
        f"{API}/auth/register",
        json={
            **REGISTER,
            "email": "weak@test.ph",
            "password": "abcdefgh",
            "confirm_password": "abcdefgh",
        },
    )
    assert weak.status_code == 400
    assert weak.json()["error"]["code"] == "VALIDATION"


def test_login_rejects_bad_password_and_unknown_email(client, seed):
    bad = client.post(
        f"{API}/auth/login",
        json={"email": "customer@test.ph", "password": "WrongPassword1"},
    )
    assert bad.status_code == 401
    assert bad.json()["error"]["code"] == "AUTH"

    unknown = client.post(
        f"{API}/auth/login",
        json={"email": "nobody@test.ph", "password": "Password123"},
    )
    assert unknown.status_code == 401


def test_login_rate_limited_after_ten_attempts(client, seed):
    for _ in range(10):
        response = client.post(
            f"{API}/auth/login",
            json={"email": "nobody@test.ph", "password": "Password123"},
        )
        assert response.status_code == 401
    blocked = client.post(
        f"{API}/auth/login",
        json={"email": "nobody@test.ph", "password": "Password123"},
    )
    assert blocked.status_code == 429
    assert blocked.json()["error"]["code"] == "RATE_LIMITED"


def test_refresh_only_accepts_refresh_tokens(client, seed):
    login = client.post(
        f"{API}/auth/login",
        json={"email": "customer@test.ph", "password": TEST_PASSWORD},
    )
    tokens = login.json()["tokens"]

    refreshed = client.post(
        f"{API}/auth/refresh",
        headers={"Authorization": f"Bearer {tokens['refresh_token']}"},
    )
    assert refreshed.status_code == 200
    assert refreshed.json()["access_token"]

    # An access token is not a refresh token.
    wrong_type = client.post(
        f"{API}/auth/refresh",
        headers={"Authorization": f"Bearer {tokens['access_token']}"},
    )
    assert wrong_type.status_code == 401


def test_me_requires_access_token_and_wraps_user(client, seed):
    anonymous = client.get(f"{API}/auth/me")
    assert anonymous.status_code == 401
    assert anonymous.json()["success"] is False

    headers = auth(client, "customer@test.ph")
    me = client.get(f"{API}/auth/me", headers=headers)
    assert me.status_code == 200
    assert me.json()["user"]["email"] == "customer@test.ph"
    assert me.json()["user"]["first_name"] == "Casey"

    login = client.post(
        f"{API}/auth/login",
        json={"email": "customer@test.ph", "password": TEST_PASSWORD},
    )
    refresh_token = login.json()["tokens"]["refresh_token"]
    wrong_type = client.get(
        f"{API}/auth/me", headers={"Authorization": f"Bearer {refresh_token}"}
    )
    assert wrong_type.status_code == 401


def test_profile_update_and_password_change(client, seed):
    headers = auth(client, "customer@test.ph")

    updated = client.patch(
        f"{API}/users/me", headers=headers, json={"full_name": "Casey Updated"}
    )
    assert updated.status_code == 200
    assert updated.json()["user"]["full_name"] == "Casey Updated"

    bad = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={"current_password": "nope", "new_password": "NewPassword123"},
    )
    assert bad.status_code == 400

    good = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={"current_password": TEST_PASSWORD, "new_password": "NewPassword123"},
    )
    assert good.status_code == 200
    relogin = client.post(
        f"{API}/auth/login",
        json={"email": "customer@test.ph", "password": "NewPassword123"},
    )
    assert relogin.status_code == 200


def test_role_restrictions_are_server_side(client, seed):
    customer = auth(client, "customer@test.ph")
    rider = auth(client, "rider1@test.ph")
    owner = auth(client, "owner1@test.ph")

    assert client.get(f"{API}/admin/stats", headers=customer).status_code == 403
    assert client.get(f"{API}/admin/stats", headers=owner).status_code == 403
    assert client.get(f"{API}/cart", headers=rider).status_code == 403
    assert client.get(f"{API}/cart", headers=owner).status_code == 403
    assert client.get(f"{API}/riders/me", headers=customer).status_code == 403
    assert client.get(f"{API}/riders/me", headers=owner).status_code == 403
    assert (
        client.post(
            f"{API}/menu-items",
            headers=customer,
            json={"restaurant_id": seed["r1"], "name": "Hack", "price": 1},
        ).status_code
        == 403
    )
