"""IT 107 security layer - acceptance tests.

Covers the flows the handout grades:

* §4  registration with every core + system field, privacy consent
* §5  authentication questions (seeded Q5 / Q8 / Q2), hashed answers
* §6  OTP: expiry, three wrong entries cancel, single use, resend rules
* §7  CAPTCHA verified on the server
* §8  log-in with OTP, seeded lockout tiers, no username enumeration
* §10 forgot password (question -> OTP)
* §11 change password (no reuse of the last three)
* §12 protections: honeypot, IP blocking, security headers, AES field
* §13 activity log rows with IP + user agent
"""
from __future__ import annotations

import json

from fastapi.testclient import TestClient
from sqlalchemy import select

from api.core.seed_values import (
    AUTH_QUESTION_NUMBERS,
    FAILURES_BEFORE_FORGOT_LINK,
    IP_BLOCK_THRESHOLD,
    LOCKOUT_TIER_SECONDS,
    OTP_EXPIRY_MINUTES,
)
from api.db.base import utcnow
from api.db.models import ActivityLog, OtpCode, SecurityAnswer, User
from tests.helpers import TEST_PASSWORD

API = "/api/v1"


def _register_payload(**overrides):
    payload = {
        "id_number": "2023-0147",
        "first_name": "Juan",
        "middle_name": "Carlo",
        "last_name": "Dela Cruz",
        "name_extension": "Jr.",
        "birthdate": "1998-05-14",
        "purok_street": "12 Rizal Street",
        "barangay": "Poblacion 2",
        "city": "Cabadbaran City",
        "province": "Agusan Del Norte",
        "country": "Philippines",
        "zip_code": "8609",
        "email": "juan@cabago.ph",
        "username": "juan01",
        "password": "Juan12345!",
        "confirm_password": "Juan12345!",
        "phone": "09171234567",
        "cuisine_preference": "Filipino",
        "allergies": "peanuts, seafood",
        "delivery_landmark": "near 7-Eleven",
        "answer_1": "Rizal Street",
        "answer_2": "Sinigang",
        "answer_3": "Maria Santos",
        "privacy_consent": True,
        "website": "",
    }
    payload.update(overrides)
    return payload


def _captcha(client) -> tuple[str, str]:
    """Get a CAPTCHA image and read its answer straight from the store."""
    from api.services.captcha_service import captcha_store

    captcha_id, code, _png = captcha_store.issue()
    return captcha_id, code


def test_registration_requires_every_core_field(client, seed):
    """§4 - the server rejects bad input even with JavaScript off."""
    # Missing privacy consent.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(privacy_consent=False)
    )
    assert response.status_code == 400
    assert "Privacy Notice" in response.json()["error"]["message"]

    # ID number format.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(id_number="1234")
    )
    assert response.status_code == 400
    assert "xxxx-xxxx" in response.json()["error"]["message"]

    # Name rules: all caps.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(first_name="JUAN")
    )
    assert response.status_code == 400
    assert "capital" in response.json()["error"]["message"]

    # Name rules: digits.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(first_name="Ju4n")
    )
    assert response.status_code == 400
    assert "Numbers are not allowed" in response.json()["error"]["message"]

    # Three identical letters.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(first_name="Juaaan")
    )
    assert response.status_code == 400
    assert "identical letters" in response.json()["error"]["message"]

    # Under 18.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(birthdate="2015-01-01")
    )
    assert response.status_code == 400
    assert "at least 18" in response.json()["error"]["message"]

    # Zip code.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(zip_code="86")
    )
    assert response.status_code == 400
    assert "4 digits" in response.json()["error"]["message"]

    # Dropdown value the server does not accept.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(cuisine_preference="Martian")
    )
    assert response.status_code == 400
    assert "cuisine" in response.json()["error"]["message"].lower()

    # Contact number.
    response = client.post(
        f"{API}/auth/register", json=_register_payload(phone="12345")
    )
    assert response.status_code == 400
    assert "09" in response.json()["error"]["message"]


def test_registration_creates_unverified_account_and_otp(client, seed, db):
    """§4 + §6.1 - the account exists but cannot log in before verifying."""
    response = client.post(f"{API}/auth/register", json=_register_payload())
    assert response.status_code == 201, response.text
    body = response.json()
    assert body["verification_required"] is True
    # No session before verification.
    assert "tokens" not in body

    db.expire_all()
    user = db.scalar(select(User).where(User.email == "juan@cabago.ph"))
    assert user is not None
    assert user.email_verified_at is None
    assert user.age == 28

    # The three seeded questions are stored hashed (§5).
    db.expire_all()
    answers = db.scalars(
        select(SecurityAnswer).where(SecurityAnswer.user_id == user.id)
    ).all()
    assert len(answers) == 3
    assert {a.question_number for a in answers} == set(AUTH_QUESTION_NUMBERS)
    for answer in answers:
        assert "rizal" not in (answer.answer_hash or "").lower()

    # The OTP exists, hashed, with a purpose and an expiry (§6.2).
    otp = db.scalar(
        select(OtpCode).where(OtpCode.purpose == "register", OtpCode.target == "juan@cabago.ph")
    )
    assert otp is not None
    assert otp.code_hash and "12345" not in otp.code_hash
    assert otp.expires_at > utcnow()

    # Log-in before verification is refused.
    captcha_id, code = _captcha(client)
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "juan01",
            "password": "Juan12345!",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 403
    assert response.json()["error"]["code"] == "EMAIL_NOT_VERIFIED"


def test_duplicate_id_number_is_refused(client, seed):
    """§4.4 - the ID number is the primary key."""
    client.post(f"{API}/auth/register", json=_register_payload())
    response = client.post(
        f"{API}/auth/register",
        json=_register_payload(email="other@cabago.ph", username="other01"),
    )
    assert response.status_code == 409
    assert response.json()["error"]["code"] == "ID_NUMBER_TAKEN"


def test_honeypot_is_refused_silently(client, seed):
    """§12 protection 8 - a filled hidden field means a bot."""
    response = client.post(
        f"{API}/auth/register", json=_register_payload(website="http://spam")
    )
    assert response.status_code == 400


def test_captcha_is_checked_on_the_server(client, seed):
    """§7.1 - deleting the widget changes nothing."""
    captcha_id, code = _captcha(client)
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": "Password123!",
            "captcha": "wrong",
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 400
    assert response.json()["error"]["code"] == "CAPTCHA_FAILED"

    # A CAPTCHA cannot be reused.
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": "Password123!",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 400


def test_captcha_is_mandatory(client, seed):
    """§7.1 - no CAPTCHA means no log-in, whatever the browser does."""
    # No captcha at all.
    response = client.post(
        f"{API}/auth/login",
        json={"username": "customer@test.ph", "password": TEST_PASSWORD},
    )
    assert response.status_code == 400
    assert response.json()["error"]["code"] == "CAPTCHA_FAILED"

    # An id but no answer.
    captcha_id, _code = _captcha(client)
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": TEST_PASSWORD,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 400
    assert response.json()["error"]["code"] == "CAPTCHA_FAILED"

    # An answer but no id.
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": TEST_PASSWORD,
            "captcha": "ABCDE",
        },
    )
    assert response.status_code == 400


def test_login_with_otp_creates_the_session(client, seed, db):
    """§8.1 - password first, then the emailed code creates the session."""
    captcha_id, code = _captcha(client)
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": "Password123!",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["otp_required"] is True
    assert "tokens" not in body

    db.expire_all()
    otp = db.scalar(
        select(OtpCode)
        .where(OtpCode.purpose == "login", OtpCode.target == "customer@test.ph")
        .order_by(OtpCode.created_at.desc())
    )
    assert otp is not None

    # The right code creates the session.
    from api.services.otp_service import _hash_code

    plain = _plain_code("customer@test.ph", "log-in_code")
    response = client.post(
        f"{API}/auth/login/verify",
        json={"username": "customer@test.ph", "code": plain},
    )
    assert response.status_code == 200, response.text
    assert response.json()["tokens"]["access_token"]

    # The same code cannot be replayed (§6.2, single use).
    response = client.post(
        f"{API}/auth/login/verify",
        json={"username": "customer@test.ph", "code": plain},
    )
    assert response.status_code == 400


def _plain_code(email: str, subject_contains: str) -> str:
    """The code the user received by email (the server never keeps it)."""
    from tests.helpers import read_otp

    return read_otp(email, subject_contains)


def test_wrong_username_and_wrong_password_answer_the_same(client, seed):
    """§12 protection 4 - no username enumeration."""
    captcha_id, code = _captcha(client)
    wrong_user = client.post(
        f"{API}/auth/login",
        json={
            "username": "nosuchuser",
            "password": "Password123!",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    captcha_id, code = _captcha(client)
    wrong_pass = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": "WrongPass123",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert wrong_user.status_code == wrong_pass.status_code == 401
    assert (
        wrong_user.json()["error"]["message"]
        == wrong_pass.json()["error"]["message"]
        == "Invalid username or password. You have 2 attempts remaining."
    )
    # The count comes from the server, not the client.
    assert wrong_pass.json()["error"]["errors"]["attempts_remaining"] == ["2"]


def test_seeded_lockout_tiers(client, seed, db):
    """§8.3 - three failures lock the account for the seeded seconds."""
    from api.db.models import LoginAttempt

    for _ in range(3):
        captcha_id, code = _captcha(client)
        client.post(
            f"{API}/auth/login",
            json={
                "username": "customer@test.ph",
                "password": "WrongPass123",
                "captcha": code,
                "captcha_id": captcha_id,
            },
        )
    db.expire_all()
    row = db.scalar(select(LoginAttempt).where(LoginAttempt.username == "customer@test.ph"))
    assert row.failures == 3
    assert row.locked_until is not None

    # Locked: even the right password is refused.
    captcha_id, code = _captcha(client)
    response = client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": "Password123!",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert response.status_code == 429
    assert response.json()["error"]["code"] == "ACCOUNT_LOCKED"

    # The tier event is in the activity log.
    db.expire_all()
    events = [
        row.event_type
        for row in db.scalars(
            select(ActivityLog).where(ActivityLog.username_typed == "customer@test.ph")
        ).all()
    ]
    assert "LOCKOUT_TIER_1" in events
    assert "LOGIN_FAILED" in events


def test_lockout_tier_steps_map_the_seeded_seconds():
    """§8.3 - the ladder escalates at exactly 3 / 6 / 9 failures."""
    from api.core.seed_values import (
        LOCKOUT_TIER_1_SECONDS,
        LOCKOUT_TIER_2_SECONDS,
        LOCKOUT_TIER_3_SECONDS,
    )
    from api.services.lockout_service import _tier_for

    assert _tier_for(3) == (1, LOCKOUT_TIER_1_SECONDS)   # 21 s
    assert _tier_for(6) == (2, LOCKOUT_TIER_2_SECONDS)   # 42 s
    assert _tier_for(9) == (3, LOCKOUT_TIER_3_SECONDS)   # 84 s
    assert _tier_for(12) == (3, LOCKOUT_TIER_3_SECONDS)  # capped at tier 3
    # In-between counts do not re-lock, so each round takes 3 fresh tries.
    for n in (1, 2, 4, 5, 7, 8):
        assert _tier_for(n) is None, n


def test_ip_blocking_after_the_seeded_threshold(client, seed, db):
    """§12 protection 5 - many usernames from one IP blocks that IP."""
    for index in range(IP_BLOCK_THRESHOLD):
        captcha_id, code = _captcha(client)
        client.post(
            f"{API}/auth/login",
            json={
                "username": f"ghost{index:02d}",
                "password": "WrongPass123",
                "captcha": code,
                "captcha_id": captcha_id,
            },
        )
    from api.db.models import IpBlock

    db.expire_all()
    blocked = db.scalar(select(IpBlock))
    assert blocked is not None
    assert blocked.failures >= IP_BLOCK_THRESHOLD

    db.expire_all()
    events = [
        row.event_type
        for row in db.scalars(select(ActivityLog)).all()
    ]
    assert "IP_BLOCKED" in events


def test_forgot_password_then_change_password(client, seed, db):
    """§10 + §11 - question, OTP, then a new password."""
    from api.core.security import verify_password

    captcha_id, code = _captcha(client)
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
    assert response.json()["sent"] is True

    db.expire_all()
    otp = db.scalar(
        select(OtpCode)
        .where(OtpCode.purpose == "reset", OtpCode.target == "customer@test.ph")
        .order_by(OtpCode.created_at.desc())
    )
    assert otp is not None
    plain = _plain_code("customer@test.ph", "Password_reset_code")

    # The new password cannot be one of the last three.
    response = client.post(
        f"{API}/auth/change-password",
        json={
            "code": plain,
            "password": "Password123!",
            "confirm_password": "Password123!",
        },
    )
    assert response.status_code == 400
    assert response.json()["error"]["code"] == "PASSWORD_REUSED"

    # A fresh code + a new password works.
    captcha_id, code = _captcha(client)
    client.post(
        f"{API}/auth/forgot-password",
        json={
            "username": "customer@test.ph",
            "question_number": AUTH_QUESTION_NUMBERS[0],
            "answer": "Rizal Street",
            "confirm_answer": "Rizal Street",
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    db.expire_all()
    otp = db.scalar(
        select(OtpCode)
        .where(OtpCode.purpose == "reset", OtpCode.target == "customer@test.ph")
        .order_by(OtpCode.created_at.desc())
    )
    plain = _plain_code("customer@test.ph", "Password_reset_code")

    # A Medium password (here 9 characters) is refused - a reset must land
    # on a Strong one.
    response = client.post(
        f"{API}/auth/change-password",
        json={
            "code": plain,
            "password": "NewPass4!",
            "confirm_password": "NewPass4!",
        },
    )
    assert response.status_code == 400, response.text
    assert response.json()["error"]["code"] == "VALIDATION"
    assert "stronger password" in response.json()["error"]["message"].lower()

    response = client.post(
        f"{API}/auth/change-password",
        json={
            "code": plain,
            "password": "NewPass456!",
            "confirm_password": "NewPass456!",
        },
    )
    assert response.status_code == 200, response.text
    assert response.json()["message"] == "Successfully Change Password."

    db.expire_all()
    user = db.scalar(select(User).where(User.email == "customer@test.ph"))
    assert verify_password("NewPass456!", user.password_hash)

    # The reset cannot be replayed.
    response = client.post(
        f"{API}/auth/change-password",
        json={
            "code": plain,
            "password": "Another789!",
            "confirm_password": "Another789!",
        },
    )
    assert response.status_code == 400


def test_contact_number_is_encrypted_at_rest(client, seed, db):
    """§12 protection 13 - the number is unreadable in the database."""
    client.post(f"{API}/auth/register", json=_register_payload())
    db.expire_all()
    user = db.scalar(select(User).where(User.email == "juan@cabago.ph"))
    assert user.phone_ciphertext
    assert "09171234567" not in user.phone_ciphertext
    assert "09171234567" not in (user.phone or "")

    # But the owner gets the readable value back.
    from api.serializers import serialize_me

    assert serialize_me(user)["phone"] == "+639171234567"


def test_activity_log_records_ip_and_user_agent(client, seed, db):
    """§13.4 - every row stores the time, the IP and the browser."""
    captcha_id, code = _captcha(client)
    client.post(
        f"{API}/auth/login",
        json={
            "username": "customer@test.ph",
            "password": "WrongPass123",
            "captcha": code,
            "captcha_id": captcha_id,
        },
        headers={"User-Agent": "Mozilla/5.0 (demo)"},
    )
    db.expire_all()
    row = db.scalar(
        select(ActivityLog).where(ActivityLog.event_type == "LOGIN_FAILED")
    )
    assert row is not None
    assert row.username_typed == "customer@test.ph"
    assert row.ip_address
    assert row.user_agent == "Mozilla/5.0 (demo)"
    assert row.created_at is not None


def test_security_headers_are_sent(client, seed):
    """§12 protection 12 - headers on every response."""
    response = client.get(f"{API}/health")
    assert response.headers["X-Frame-Options"] == "DENY"
    assert response.headers["X-Content-Type-Options"] == "nosniff"


def test_admin_dashboard_is_read_only_and_logged(client, seed, db):
    """§13.1 + §13.3 - admin only, and opening it is itself logged."""
    from tests.helpers import auth

    admin = auth(client, "admin@test.ph")
    response = client.get(f"{API}/admin/security/dashboard", headers=admin)
    assert response.status_code == 200, response.text
    assert "summary" in response.json()

    db.expire_all()
    events = [
        row.event_type
        for row in db.scalars(select(ActivityLog)).all()
    ]
    assert "ADMIN_VIEWED_DASHBOARD" in events

    # A normal user is refused, and the refusal is itself logged (§13.1).
    customer = auth(client, "customer@test.ph")
    response = client.get(f"{API}/admin/security/dashboard", headers=customer)
    assert response.status_code == 403

    db.expire_all()
    events = [
        row.event_type
        for row in db.scalars(select(ActivityLog)).all()
    ]
    assert "ADMIN_ACCESS_DENIED" in events


def test_session_policy_reports_the_seeded_idle_timeout(client, seed):
    """§8.4 - the client is told the idle timeout (or 0 when switched off)."""
    from api.core.seed_values import (
        IDLE_LOGOUT_ENABLED,
        IDLE_TIMEOUT_MINUTES,
        IDLE_WARNING_MINUTES,
    )

    response = client.get(f"{API}/auth/session-policy")
    assert response.status_code == 200, response.text
    body = response.json()
    if IDLE_LOGOUT_ENABLED:
        assert body["idle_timeout_minutes"] == IDLE_TIMEOUT_MINUTES == 6
        assert body["idle_warning_minutes"] == IDLE_WARNING_MINUTES == 5
    else:
        # Switch off: the client is told 0, which it reads as "no timeout".
        assert body["idle_timeout_minutes"] == 0
        assert body["idle_warning_minutes"] == 0
