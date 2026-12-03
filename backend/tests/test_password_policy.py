"""Shared password policy + server-owned log-in attempt counts.

The policy is one rule set for registration, password reset and in-app
changes: 8-64 characters with an uppercase letter, a lowercase letter, a
number and a special character. The browser mirrors it for live feedback;
these tests prove the server enforces it even when the browser is bypassed.
"""
from __future__ import annotations

from api.core.seed_values import AUTH_QUESTION_NUMBERS
from tests.helpers import API, TEST_PASSWORD, captcha, read_otp


def _register_payload(**overrides):
    payload = {
        "id_number": "2024-0101",
        "first_name": "Maria",
        "middle_name": None,
        "last_name": "Santos",
        "name_extension": None,
        "birthdate": "1998-05-14",
        "purok_street": "12 Rizal Street",
        "barangay": "Poblacion 2",
        "city": "Cabadbaran City",
        "province": "Agusan Del Norte",
        "country": "Philippines",
        "zip_code": "8609",
        "email": "policy@test.ph",
        "username": "policy01",
        "password": "GoodPass1!",
        "confirm_password": "GoodPass1!",
        "phone": "09171234567",
        "cuisine_preference": "Filipino",
        "allergies": None,
        "delivery_landmark": None,
        "answer_1": "Rizal Street",
        "answer_2": "Sinigang",
        "answer_3": "Maria Santos",
        "privacy_consent": True,
        "website": "",
    }
    payload.update(overrides)
    return payload


def _login(client, username: str, password: str):
    captcha_id, code = captcha()
    return client.post(
        f"{API}/auth/login",
        json={
            "username": username,
            "password": password,
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )


def test_registration_rejects_each_missing_password_class(client, seed):
    """Every rule is enforced server-side, one missing class at a time."""
    bad_passwords = {
        "no-upper": "lowercase1!",
        "no-lower": "UPPERCASE1!",
        "no-number": "NoNumber!!",
        "no-special": "NoSpecial1",
        "too-short": "Aa1!",
    }
    for index, (label, password) in enumerate(bad_passwords.items()):
        response = client.post(
            f"{API}/auth/register",
            json=_register_payload(
                id_number=f"2024-{100 + index:04d}",
                email=f"{label}@test.ph",
                username=f"user{index:02d}",
                password=password,
                confirm_password=password,
            ),
        )
        assert response.status_code == 400, (label, response.text)
        body = response.json()["error"]
        assert body["code"] == "VALIDATION"
        assert "password" in body["errors"]

    accepted = client.post(f"{API}/auth/register", json=_register_payload())
    assert accepted.status_code == 201, accepted.text


def test_reset_uses_the_same_password_policy(client, seed):
    """A reset cannot save a password registration would reject."""
    captcha_id, code = captcha()
    response = client.post(
        f"{API}/auth/forgot-password",
        json={
            "username": "customer@test.ph",
            "question_number": AUTH_QUESTION_NUMBERS[0],
            "answer": "rizal street",
            "confirm_answer": "rizal street",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 200, response.text
    reset_code = read_otp("customer@test.ph", "Password_reset_code")

    weak = client.post(
        f"{API}/auth/change-password",
        json={
            "code": reset_code,
            "password": "NoSpecial1",
            "confirm_password": "NoSpecial1",
        },
    )
    assert weak.status_code == 400
    assert "password" in weak.json()["error"]["errors"]

    # The rejected attempt did not consume the reset code.
    good = client.post(
        f"{API}/auth/change-password",
        json={
            "code": reset_code,
            "password": "GoodPass1!",
            "confirm_password": "GoodPass1!",
        },
    )
    assert good.status_code == 200, good.text


def test_login_returns_server_owned_attempts_remaining(client, seed):
    """Wrong password -> 2 left, then 1 left, then the seeded lock."""
    first = _login(client, "customer@test.ph", "WrongPass1!")
    assert first.status_code == 401
    assert first.json()["error"]["message"] == (
        "Invalid username or password. You have 2 attempts remaining."
    )
    assert first.json()["error"]["errors"]["attempts_remaining"] == ["2"]

    second = _login(client, "customer@test.ph", "WrongPass1!")
    assert second.status_code == 401
    assert second.json()["error"]["message"] == (
        "Invalid username or password. You have 1 attempt remaining."
    )
    assert second.json()["error"]["errors"]["attempts_remaining"] == ["1"]

    third = _login(client, "customer@test.ph", "WrongPass1!")
    assert third.status_code == 429
    assert third.json()["error"]["code"] == "ACCOUNT_LOCKED"
    assert third.json()["error"]["errors"]["attempts_remaining"] == ["0"]

    # The correct password is refused while the lock is active.
    locked = _login(client, "customer@test.ph", TEST_PASSWORD)
    assert locked.status_code == 429


def test_unknown_username_gets_the_same_wording(client, seed):
    """No enumeration: only the counter differs, never the wording."""
    unknown = _login(client, "no-such-user", "WrongPass1!")
    known = _login(client, "customer@test.ph", "WrongPass1!")
    assert unknown.status_code == known.status_code == 401
    assert (
        unknown.json()["error"]["message"]
        == known.json()["error"]["message"]
        == "Invalid username or password. You have 2 attempts remaining."
    )
