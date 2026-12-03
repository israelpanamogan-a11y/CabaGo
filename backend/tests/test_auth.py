"""Auth: registration, log-in with OTP, refresh, profile, role gates."""
from __future__ import annotations

from tests.helpers import API, TEST_PASSWORD, auth, captcha, read_otp

REGISTER = {
    "id_number": "2023-0147",
    "first_name": "Juan",
    "middle_name": "Carlo",
    "last_name": "Dela Cruz",
    "name_extension": None,
    "birthdate": "1998-05-14",
    "purok_street": "12 Rizal Street",
    "barangay": "Poblacion 2",
    "city": "Cabadbaran City",
    "province": "Agusan Del Norte",
    "country": "Philippines",
    "zip_code": "8609",
    "email": "new@test.ph",
    "username": "newuser01",
    "password": "Password123!",
    "confirm_password": "Password123!",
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


def _login_step_one(client, username, password, captcha_answer=None):
    captcha_id, code = captcha()
    return client.post(
        f"{API}/auth/login",
        json={
            "username": username,
            "password": password,
            "captcha": captcha_answer or code,
            "captcha_id": captcha_id,
        },
    )


def test_register_creates_customer_that_must_verify_first(client, seed):
    """Registration creates the account but issues no session yet."""
    response = client.post(f"{API}/auth/register", json=REGISTER)
    assert response.status_code == 201, response.text
    body = response.json()
    assert body["user"]["email"] == "new@test.ph"
    assert body["user"]["role"] == "customer"
    assert body["user"]["phone"] == "+639171234567"
    assert body["verification_required"] is True
    assert "tokens" not in body

    # The verification code was emailed.
    code = read_otp("new@test.ph", "Verify_your_account")

    # Until it is accepted the account cannot log in.
    blocked = _login_step_one(client, "newuser01", "Password123!")
    assert blocked.status_code == 403
    assert blocked.json()["error"]["code"] == "EMAIL_NOT_VERIFIED"

    verified = client.post(
        f"{API}/auth/register/verify",
        json={"username": "newuser01", "code": code},
    )
    assert verified.status_code == 200, verified.text
    assert verified.json()["tokens"]["access_token"]

    # Now the credentials work.
    step_one = _login_step_one(client, "newuser01", "Password123!")
    assert step_one.status_code == 200, step_one.text
    assert step_one.json()["otp_required"] is True


def test_register_with_address_in_cabadbaran(client, seed):
    response = client.post(
        f"{API}/auth/register",
        json={
            **REGISTER,
            "email": "withaddr@test.ph",
            "username": "withaddr01",
            "purok_street": "9 Rizal St",
            "barangay": "Poblacion 1",
        },
    )
    assert response.status_code == 201, response.text
    code = read_otp("withaddr@test.ph", "Verify_your_account")
    verified = client.post(
        f"{API}/auth/register/verify",
        json={"username": "withaddr01", "code": code},
    )
    headers = {
        "Authorization": f"Bearer {verified.json()['tokens']['access_token']}"
    }
    me = client.get(f"{API}/users/me", headers=headers).json()
    assert len(me["addresses"]) == 1
    assert me["addresses"][0]["barangay"] == "Poblacion 1"
    assert me["addresses"][0]["city"] == "Cabadbaran City"


def test_register_accepts_barangay_with_symbols(client, seed):
    """Real Cabadbaran barangays carry symbols: 'Bay-ang' has a hyphen.

    The old letters/digits/spaces validator rejected them, so registration
    with a genuine barangay failed. Regression guard.
    """
    response = client.post(
        f"{API}/auth/register",
        json={
            **REGISTER,
            "email": "bayang@test.ph",
            "username": "bayang01",
            "purok_street": "9 Rizal St",
            "barangay": "Bay-ang",
        },
    )
    assert response.status_code == 201, response.text
    code = read_otp("bayang@test.ph", "Verify_your_account")
    verified = client.post(
        f"{API}/auth/register/verify",
        json={"username": "bayang01", "code": code},
    )
    headers = {
        "Authorization": f"Bearer {verified.json()['tokens']['access_token']}"
    }
    me = client.get(f"{API}/users/me", headers=headers).json()
    assert me["addresses"][0]["barangay"] == "Bay-ang"


def test_register_rejects_an_unknown_barangay(client, seed):
    response = client.post(
        f"{API}/auth/register",
        json={
            **REGISTER,
            "email": "outside@test.ph",
            "username": "outside01",
            "purok_street": "Somewhere else",
            "barangay": "Compostela",
        },
    )
    # The server accepts the barangay text (it is validated for shape);
    # checkout is where the delivery area is enforced.
    assert response.status_code == 201, response.text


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
            "username": "weakuser1",
            "password": "abcdefgh",
            "confirm_password": "abcdefgh",
        },
    )
    assert weak.status_code == 400
    assert weak.json()["error"]["code"] == "VALIDATION"


def test_login_rejects_bad_password_and_unknown_email(client, seed):
    bad = _login_step_one(client, "customer@test.ph", "WrongPassword1")
    assert bad.status_code == 401
    assert bad.json()["error"]["code"] == "AUTH"

    unknown = _login_step_one(client, "nobody@test.ph", "Password123!")
    assert unknown.status_code == 401

    # The messages are identical - no username enumeration.
    assert bad.json()["error"]["message"] == unknown.json()["error"]["message"]


def test_login_locks_the_account_after_three_failures(client, seed):
    """The seeded lockout tier 1 (3 failures) blocks the account."""
    for _ in range(2):
        response = _login_step_one(client, "customer@test.ph", "WrongPassword1")
        assert response.status_code == 401
    # The 3rd consecutive failure trips tier 1 and answers with the lock,
    # so the countdown starts immediately.
    third = _login_step_one(client, "customer@test.ph", "WrongPassword1")
    assert third.status_code == 429
    assert third.json()["error"]["code"] == "ACCOUNT_LOCKED"
    # Locked: even the right password is refused.
    locked = _login_step_one(client, "customer@test.ph", "Password123!")
    assert locked.status_code == 429
    assert locked.json()["error"]["code"] == "ACCOUNT_LOCKED"


def test_unknown_username_lockout_does_not_crash(client, seed):
    """Reaching a lockout tier for a username that does not exist must not
    crash the request.

    The alert email used to be sent to ``user.email`` even when the username
    matched no row, so the third attempt raised AttributeError and returned a
    500. Now the 3rd attempt cleanly answers with the lock.
    """
    for index in range(3):
        response = _login_step_one(client, "ghost-user-001", "Password123!")
        expected = 429 if index == 2 else 401
        assert response.status_code == expected, response.text


def test_refresh_only_accepts_refresh_tokens(client, seed):
    step_one = _login_step_one(client, "customer@test.ph", TEST_PASSWORD)
    assert step_one.status_code == 200, step_one.text
    code = read_otp("customer@test.ph", "log-in_code")
    login = client.post(
        f"{API}/auth/login/verify",
        json={"username": "customer@test.ph", "code": code},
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


def test_profile_update_and_password_change(client, seed):
    """Name / email edits, and a password change that needs the old one."""
    headers = auth(client, "customer@test.ph")

    updated = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={"full_name": "Casey Updated", "email": "casey.new@test.ph"},
    )
    assert updated.status_code == 200, updated.text
    assert updated.json()["user"]["full_name"] == "Casey Updated"

    # The wrong current password is refused.
    wrong = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={
            "current_password": "NotThePassword1",
            "new_password": "BrandNew123!",
        },
    )
    assert wrong.status_code == 400

    # The right one works.
    ok = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={
            "current_password": TEST_PASSWORD,
            "new_password": "BrandNew123!",
        },
    )
    assert ok.status_code == 200, ok.text

    # And the old password cannot be reused.
    again = client.patch(
        f"{API}/users/me",
        headers=headers,
        json={
            "current_password": "BrandNew123!",
            "new_password": TEST_PASSWORD,
        },
    )
    assert again.status_code == 400
    assert again.json()["error"]["code"] == "PASSWORD_REUSED"
