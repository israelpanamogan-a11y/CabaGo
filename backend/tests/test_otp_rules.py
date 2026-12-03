"""The OTP rules from the handout, one test each.

Covers the cases a defense panel is likely to poke at:

* the right code works, and works only once
* three wrong entries cancel the code - the right one then fails too
* the log-in step produces no tokens until the code is verified
* the database never contains the plain code
* the email carries both a text and an HTML version, and the exact expiry
"""
from __future__ import annotations

from api.core.seed_values import OTP_EXPIRY_MINUTES, OTP_MAX_ATTEMPTS
from api.db.models import OtpCode
from api.services import email_service
from tests.helpers import API, captcha

LOGIN = f"{API}/auth/login"
VERIFY = f"{API}/auth/login/verify"


def _step_one(client, email: str = "customer@test.ph") -> dict:
    """Password + CAPTCHA. Returns the JSON body (includes dev_code)."""
    captcha_id, code = captcha()
    response = client.post(
        LOGIN,
        json={
            "username": email,
            "password": "Password123!",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 200, response.text
    return response.json()


def _latest(db, email: str = "customer@test.ph") -> OtpCode:
    row = (
        db.query(OtpCode)
        .filter(OtpCode.purpose == "login", OtpCode.target == email)
        .order_by(OtpCode.created_at.desc())
        .first()
    )
    assert row is not None
    return row


def _wrong_code(right: str) -> str:
    """A 6-digit code that is definitely not the right one."""
    return "000000" if right != "000000" else "111111"


def test_the_correct_code_signs_in_once(client, seed, db):
    body = _step_one(client)
    code = body["dev_code"]

    first = client.post(VERIFY, json={"username": "customer@test.ph", "code": code})
    assert first.status_code == 200, first.text
    assert first.json()["tokens"]["access_token"]

    # Single use: the same code cannot mint a second session.
    second = client.post(VERIFY, json={"username": "customer@test.ph", "code": code})
    assert second.status_code == 400, second.text
    assert second.json()["error"]["code"] == "OTP_INVALID"


def test_three_wrong_entries_cancel_even_the_right_code(client, seed, db):
    code = _step_one(client)["dev_code"]
    wrong = _wrong_code(code)

    for _ in range(OTP_MAX_ATTEMPTS):
        response = client.post(
            VERIFY, json={"username": "customer@test.ph", "code": wrong}
        )
        assert response.status_code == 400, response.text

    # The right code is now dead too: the code was cancelled.
    after = client.post(VERIFY, json={"username": "customer@test.ph", "code": code})
    assert after.status_code == 400, after.text
    assert after.json()["error"]["code"] == "OTP_INVALID"
    assert _latest(db).used_at is not None


def test_step_one_issues_no_tokens_and_protected_routes_stay_closed(client, seed):
    """The OTP step cannot be skipped: step one proves nothing yet."""
    body = _step_one(client)
    assert body["otp_required"] is True
    assert "tokens" not in body
    assert "access_token" not in str(body)

    # No code yet -> no session -> the protected endpoint refuses.
    me = client.get(f"{API}/auth/me")
    assert me.status_code == 401, me.text

    # An empty code cannot open the session either.
    empty = client.post(VERIFY, json={"username": "customer@test.ph", "code": ""})
    assert empty.status_code == 400, empty.text


def test_the_database_never_stores_the_plain_code(client, seed, db):
    code = _step_one(client)["dev_code"]
    row = _latest(db)

    assert row.code_hash != code
    assert code not in row.code_hash
    assert row.code_hash.startswith("$2")      # bcrypt format
    assert row.attempts == 0
    assert row.used_at is None
    assert row.expires_at is not None


def test_every_purpose_has_its_own_subject():
    assert email_service.otp_subject("register") == "Verify your account"
    assert email_service.otp_subject("login") == "Your log-in code"
    assert email_service.otp_subject("reset") == "Password reset code"


def test_the_email_has_both_versions_and_the_exact_expiry():
    text, html = email_service.otp_bodies("login", "123456")

    for version in (text, html):
        assert "123456" in version
        assert "Your log-in code" in version
        assert email_service.IGNORE_LINE in version
        assert email_service.otp_expiry_text() in version
        assert f"{OTP_EXPIRY_MINUTES} minutes" in version
        assert "CabaGo" in version

    assert "<" not in text            # the text part is not HTML
    assert "<div" in html             # the HTML part is


# ---------------------------------------------------------------------
# Which roles need the emailed code (handout §8)
# ---------------------------------------------------------------------
def _login_body(client, email: str, password: str = "Password123!") -> dict:
    """Password + CAPTCHA only; whatever the role's flow does next."""
    captcha_id, code = captcha()
    response = client.post(
        LOGIN,
        json={
            "username": email,
            "password": password,
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 200, response.text
    return response.json()


def test_admin_and_rider_sign_in_without_the_emailed_code(client, seed, db):
    """Admin and rider are provisioned accounts, so the OTP is skipped."""
    for email, role in (("admin@test.ph", "admin"), ("rider1@test.ph", "rider")):
        body = _login_body(client, email)

        assert body["otp_required"] is False
        assert body["tokens"]["access_token"]
        assert body["user"]["role"] == role

        # No log-in code was ever issued for them.
        issued = (
            db.query(OtpCode)
            .filter(OtpCode.purpose == "login", OtpCode.target == email)
            .count()
        )
        assert issued == 0


def test_customer_and_restaurant_still_need_the_emailed_code(client, seed):
    """The self-registered roles are unchanged: no tokens before verify."""
    for email in ("customer@test.ph", "owner1@test.ph"):
        body = _login_body(client, email)

        assert body["otp_required"] is True
        assert "tokens" not in body
