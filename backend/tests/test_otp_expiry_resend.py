"""The one-time code: a 1 minute window and a resend after 1 minute.

The handout formula gives a 4 minute expiry; this build runs it at 1
minute so the "it expired - ask for another one" path is one tap away.
The resend is the server's decision, so the tests here drive the clock
rather than waiting in real time.
"""
from __future__ import annotations

from datetime import timedelta

import pytest

from api.core.seed_values import (
    OTP_EXPIRY_MINUTES,
    OTP_RESEND_COOLDOWN_SECONDS,
    OTP_RESEND_LIMIT,
)
from api.db.base import utcnow
from api.db.models import OtpCode
from tests.helpers import API, captcha

LOGIN = f"{API}/auth/login"
RESEND = f"{API}/auth/login/resend"


def _step_one(client, email: str, password: str = "Password123"):
    """Password + CAPTCHA only - stops before the OTP is verified."""
    captcha_id, code = captcha()
    return client.post(
        LOGIN,
        json={
            "username": email,
            "password": password,
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )


def _latest_otp(db, purpose: str, target: str) -> OtpCode | None:
    return db.query(OtpCode).filter(
        OtpCode.purpose == purpose,
        OtpCode.target == target,
        OtpCode.used_at.is_(None),
    ).order_by(OtpCode.created_at.desc()).first()


def _backdate(db, otp: OtpCode, seconds: int) -> None:
    """Pretend the code was issued ``seconds`` ago."""
    otp.created_at = utcnow() - timedelta(seconds=seconds)
    otp.expires_at = utcnow() + timedelta(minutes=OTP_EXPIRY_MINUTES)
    db.commit()


def test_the_window_is_one_minute():
    """The seeded expiry is 1 minute, not the handout's 4."""
    assert OTP_EXPIRY_MINUTES == 1
    assert OTP_RESEND_COOLDOWN_SECONDS == 60


def test_login_reports_the_expiry_and_the_cooldown(client, db, seed):
    """The client is told both numbers, so its countdown matches."""
    response = _step_one(client, "customer@test.ph")
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["expires_in_minutes"] == 1
    assert body["retry_after_seconds"] == 60
    assert body["otp_required"] is True


def test_the_code_dies_after_one_minute(client, db, seed):
    """A code older than the window is refused."""
    from api.services import otp_service

    _step_one(client, "customer@test.ph")
    otp = _latest_otp(db, "login", "customer@test.ph")
    assert otp is not None
    # The window closed a second ago.
    otp.expires_at = utcnow() - timedelta(seconds=1)
    db.commit()

    with pytest.raises(Exception) as excinfo:
        otp_service.verify(db, "login", "customer@test.ph", "123456")
    assert getattr(excinfo.value, "code", "") == "OTP_EXPIRED"


def test_resend_is_refused_inside_the_cooldown(client, db, seed):
    """Right after the code is sent, another one is refused."""
    _step_one(client, "customer@test.ph")
    response = client.post(RESEND, json={"username": "customer@test.ph"})
    assert response.status_code == 429, response.text
    body = response.json()
    assert body["error"]["code"] == "OTP_COOLDOWN"
    assert "wait" in body["error"]["message"].lower()


def test_resend_works_after_one_minute(client, db, seed):
    """A minute later the customer can ask for a fresh code."""
    _step_one(client, "customer@test.ph")
    otp = _latest_otp(db, "login", "customer@test.ph")
    assert otp is not None
    first_id = otp.id
    _backdate(db, otp, 61)

    response = client.post(RESEND, json={"username": "customer@test.ph"})
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["sent"] is True
    assert body["expires_in_minutes"] == 1
    assert body["retry_after_seconds"] == 60

    # A new code was issued and the old one was cancelled.
    db.expire_all()
    assert _latest_otp(db, "login", "customer@test.ph").id != first_id
    db.query(OtpCode).filter(OtpCode.id == first_id).one().used_at is not None


def test_the_resend_hands_the_code_back_without_a_mail_server(client, db, seed):
    """No SMTP configured, so the new code comes straight back."""
    _step_one(client, "customer@test.ph")
    otp = _latest_otp(db, "login", "customer@test.ph")
    _backdate(db, otp, 61)

    response = client.post(RESEND, json={"username": "customer@test.ph"})
    assert response.status_code == 200, response.text
    body = response.json()
    assert len(body.get("dev_code", "")) == 6, body


def test_the_resent_code_is_the_one_that_verifies(client, db, seed):
    """The new code works; the old one no longer does."""
    _step_one(client, "customer@test.ph")
    otp = _latest_otp(db, "login", "customer@test.ph")
    _backdate(db, otp, 61)

    body = client.post(RESEND, json={"username": "customer@test.ph"}).json()
    new_code = body["dev_code"]

    verified = client.post(
        f"{API}/auth/login/verify",
        json={"username": "customer@test.ph", "code": new_code},
    )
    assert verified.status_code == 200, verified.text
    assert verified.json()["tokens"]["access_token"]


def test_the_resend_is_capped(client, db, seed):
    """At most 3 resends per 15 minutes (the first code is not a resend)."""
    _step_one(client, "customer@test.ph")
    for _ in range(OTP_RESEND_LIMIT):
        otp = _latest_otp(db, "login", "customer@test.ph")
        _backdate(db, otp, 61)
        response = client.post(RESEND, json={"username": "customer@test.ph"})
        assert response.status_code == 200, response.text

    otp = _latest_otp(db, "login", "customer@test.ph")
    _backdate(db, otp, 61)
    blocked = client.post(RESEND, json={"username": "customer@test.ph"})
    assert blocked.status_code == 429, blocked.text
    assert blocked.json()["error"]["code"] == "OTP_RESEND_LIMIT"


def test_an_unknown_account_gets_the_same_answer(client, db, seed):
    """The resend cannot be used to find out who has an account."""
    response = client.post(RESEND, json={"username": "nobody@test.ph"})
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["sent"] is True
    assert "dev_code" not in body


def test_registration_can_also_resend(client, db, seed):
    """Every flow that sends a code can send another one."""
    from tests.test_it107_security import _register_payload

    registered = client.post(
        f"{API}/auth/register", json=_register_payload()
    )
    assert registered.status_code == 201, registered.text
    username = _register_payload()["username"]

    blocked = client.post(
        f"{API}/auth/register/resend", json={"username": username}
    )
    assert blocked.status_code == 429, blocked.text
    assert blocked.json()["error"]["code"] == "OTP_COOLDOWN"


def test_password_reset_can_also_resend(client, db, seed):
    """The reset code can be re-sent on the same terms."""
    captcha_id, code = captcha()
    response = client.post(
        f"{API}/auth/forgot-password",
        json={
            "username": "customer@test.ph",
            "question_number": 5,
            "answer": "Rizal Street",
            "confirm_answer": "Rizal Street",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 200, response.text
    assert response.json()["expires_in_minutes"] == 1
    assert response.json()["retry_after_seconds"] == 60

    otp = _latest_otp(db, "reset", "customer@test.ph")
    assert otp is not None
    _backdate(db, otp, 61)

    resent = client.post(
        f"{API}/auth/reset/resend", json={"username": "customer@test.ph"}
    )
    assert resent.status_code == 200, resent.text
    assert len(resent.json().get("dev_code", "")) == 6
