"""Authentication: registration, log-in with OTP, recovery (handout §4-§11).

Flows implemented here
----------------------
**Register** (§4, §6)  - every core field + this system's fields, three
authentication questions, privacy consent. The account is created but
*not* verified: a registration OTP is emailed and the account cannot log
in until it is accepted.

**Log in** (§8)  - username + password + CAPTCHA. On success a log-in
OTP is emailed; the session only exists once that code is accepted.

**Forgot password** (§10)  - username + CAPTCHA + one security question.
A reset OTP is emailed; the Change Password page only opens for the
holder of that code.

**Change password** (§11)  - new password, checked against the strength
meter and the last three passwords, then the reset is used up.

Every failure is written to the activity log with the IP and the browser
(handout §13.4).
"""
from __future__ import annotations

import random
import string
from datetime import datetime, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.encryption import blind_index, encrypt_field, mask_phone
from ..core.exceptions import ApiError
from ..core.security import create_tokens, hash_password, verify_password
from ..core.seed_values import (
    FAILURES_BEFORE_FORGOT_LINK,
    OTP_EXPIRY_MINUTES,
    OTP_REQUIRED_ROLES,
    OTP_RESEND_COOLDOWN_SECONDS,
    OTP_RESEND_LIMIT,
    STUDENT_NUMBER,
)
from ..core.validators import (
    normalize_answer,
    normalize_phone,
    password_strength,
    validate_address_part,
    validate_allergies,
    validate_barangay,
    validate_birthdate,
    validate_cuisine,
    validate_email,
    validate_id_number,
    validate_landmark,
    validate_name_extension,
    validate_name_part,
    validate_password,
    validate_password_confirmation,
    validate_privacy_consent,
    validate_security_answer,
    validate_strong_password,
    validate_username,
    validate_zip,
)
from ..db.base import utcnow
from ..db.models import Address, OtpCode, Role, User
from ..serializers import serialize_me
from . import activity_log, email_service, lockout_service, otp_mailer, otp_service
from . import security_service

#: One message for every kind of bad credential (handout §12, protection 4).
#: The log-in path appends the server-owned remaining-attempt count, so an
#: unknown username and a wrong password read exactly the same.
GENERIC_LOGIN_ERROR = "Invalid username or password."


def _now_philippine() -> str:
    """Timestamp in Philippine time for the alert emails (handout §9.2)."""
    from datetime import timezone as _tz

    utc = datetime.now(_tz.utc) + timedelta(hours=8)
    return utc.strftime("%d %B %Y, %I:%M %S %p")


def _find_user(db: Session, username: str) -> User | None:
    text = (username or "").strip()
    if not text:
        return None
    user = db.scalar(select(User).where(User.username == text))
    if user is None:
        user = db.scalar(select(User).where(User.email == text.lower()))
    return user


def _masked_email(email: str | None) -> str:
    if not email or "@" not in email:
        return "your inbox"
    name, domain = email.split("@", 1)
    if len(name) <= 2:
        masked = name[0] + "***"
    else:
        masked = name[0] + "***" + name[-1]
    return f"{masked}@{domain}"


# =====================================================================
# Registration (handout §4, §6)
# =====================================================================
def register(db: Session, payload: dict, request=None, *, background=None) -> dict:
    """Create an unverified account and email the registration OTP."""
    # --- protection 8: honeypot -------------------------------------
    # A hidden field real people never fill. A bot fills it, so the
    # request is refused *silently* (no error message that would help
    # the bot learn).
    if (payload.get("website") or "").strip():
        raise ApiError(400, "Registration could not be processed.")

    # --- privacy consent (handout §4.3) ----------------------------
    validate_privacy_consent(payload.get("privacy_consent"))

    # --- core field validation (handout §4.4 - §4.9) ---------------
    id_number = validate_id_number(payload.get("id_number"))
    first_name = validate_name_part(payload.get("first_name"), "first_name", "First Name")
    middle_name = validate_name_part(
        payload.get("middle_name"), "middle_name", "Middle Name"
    )
    last_name = validate_name_part(payload.get("last_name"), "last_name", "Family Name")
    name_extension = validate_name_extension(payload.get("name_extension"))
    birthdate, age = validate_birthdate(payload.get("birthdate"))

    purok_street = validate_address_part(
        payload.get("purok_street"), "purok_street", "Purok / Street", title_case=False
    )
    # "Bay-ang" (hyphen) and "Poblacion 2" (digit) are real barangays, so
    # use the dedicated validator that accepts place-name symbols.
    barangay = validate_barangay(payload.get("barangay"))
    city = validate_address_part(payload.get("city"), "city", "Municipality / City", title_case=True)
    province = validate_address_part(
        payload.get("province"), "province", "Province", title_case=True
    )
    country = validate_address_part(
        payload.get("country"), "country", "Country", title_case=True
    )
    zip_code = validate_zip(payload.get("zip_code"))

    email = validate_email(payload.get("email"))
    username = validate_username(payload.get("username"))
    password = validate_password(payload.get("password"))
    validate_password_confirmation(password, payload.get("confirm_password"))

    # --- system fields (handout §4.2) ------------------------------
    phone = normalize_phone(payload.get("phone"))
    cuisine = validate_cuisine(payload.get("cuisine_preference"))
    allergies = validate_allergies(payload.get("allergies"))
    landmark = validate_landmark(payload.get("delivery_landmark"))

    # --- authentication questions (handout §5) ----------------------
    answers = [
        validate_security_answer(payload.get("answer_1"), "answer_1"),
        validate_security_answer(payload.get("answer_2"), "answer_2"),
        validate_security_answer(payload.get("answer_3"), "answer_3"),
    ]

    # --- uniqueness (handout §4.4) ---------------------------------
    if db.scalar(select(User).where(User.id_number == id_number)):
        raise ApiError(
            409,
            "This ID Number is already registered.",
            errors={"id_number": ["This ID Number is already registered."]},
            code="ID_NUMBER_TAKEN",
        )
    if db.scalar(select(User).where(User.username == username)):
        raise ApiError(
            409,
            "That username is already taken.",
            errors={"username": ["That username is already taken."]},
            code="USERNAME_TAKEN",
        )
    if db.scalar(select(User).where(User.email == email)):
        raise ApiError(
            409,
            "This email is already registered.",
            errors={"email": ["This email is already registered."]},
            code="EMAIL_TAKEN",
        )

    role = db.scalar(select(Role).where(Role.name == "customer"))
    if not role:
        raise ApiError(500, "Customer role is not configured.")

    full_name = " ".join(
        part for part in (first_name, middle_name, last_name) if part
    )

    user = User(
        full_name=full_name,
        first_name=first_name,
        middle_name=middle_name,
        last_name=last_name,
        name_extension=name_extension,
        email=email,
        username=username,
        id_number=id_number,
        birthdate=datetime.combine(birthdate, datetime.min.time()),
        age=age,
        purok_street=purok_street,
        address_barangay=barangay,
        address_city=city,
        address_province=province,
        address_country=country,
        zip_code=zip_code,
        cuisine_preference=cuisine,
        allergies=allergies,
        delivery_landmark=landmark,
        # The real contact number is encrypted (protection 13); the plain
        # column only keeps a masked hint.
        phone=mask_phone(phone),
        phone_ciphertext=encrypt_field(phone),
        phone_index=blind_index(phone),
        password_hash=hash_password(password),
        role_id=role.id,
        privacy_consent_at=utcnow(),
        is_active=True,
    )
    db.add(user)
    db.flush()

    db.add(
        Address(
            user_id=user.id,
            label="Home",
            street=purok_street,
            barangay=barangay,
            city=city,
            is_default=True,
        )
    )
    security_service.save_answers(
        db, user.id, [normalize_answer(a) for a in answers]
    )
    security_service.record_password(db, user.id, user.password_hash)

    # --- registration OTP (handout §6.1) ----------------------------
    _, code = otp_service.issue(
        db, otp_service.REGISTER, email, user_id=user.id
    )
    # The SMTP round trip happens after the response is sent.
    otp_mailer.queue_otp_email(
        background,
        db,
        to_address=email,
        code=code,
        purpose=otp_service.REGISTER,
        user_id=user.id,
    )

    activity_log.record(
        db,
        activity_log.REGISTERED,
        request=request,
        username_typed=username,
        user_id=user.id,
        details=f"id_number={id_number}",
    )
    activity_log.record(
        db,
        activity_log.OTP_SENT,
        request=request,
        username_typed=username,
        user_id=user.id,
        details=f"purpose=register expires_in={OTP_EXPIRY_MINUTES}min",
    )
    db.commit()

    return {
        "user": serialize_me(user),
        "verification_required": True,
        "email": _masked_email(email),
        "expires_in_minutes": OTP_EXPIRY_MINUTES,
        "message": "Account created. Check your email for the verification code.",
        # When the client may ask for another code.
        "retry_after_seconds": OTP_RESEND_COOLDOWN_SECONDS,
        # Development convenience (no SMTP configured, not production):
        # the code is echoed back so the demo works without an inbox.
        **({"dev_code": code} if email_service.expose_codes() else {}),
    }


def verify_registration(db: Session, username: str, code: str, request=None) -> dict:
    """Accept the registration OTP and activate the account."""
    user = _find_user(db, username)
    email = user.email if user else (username or "").strip().lower()
    try:
        otp_service.verify(db, otp_service.REGISTER, email, code)
    except ApiError:
        activity_log.record(
            db,
            activity_log.OTP_FAILED,
            request=request,
            username_typed=username,
            details="purpose=register",
        )
        db.commit()
        raise
    if user is None:
        raise ApiError(400, "That code is incorrect.", code="OTP_INVALID")
    user.email_verified_at = utcnow()
    activity_log.record(
        db,
        activity_log.ACCOUNT_VERIFIED,
        request=request,
        username_typed=username,
        user_id=user.id,
    )
    db.commit()
    return {
        "user": serialize_me(user),
        "tokens": create_tokens(user.id, user.role_name or "customer"),
        "message": "Account verified. You are signed in.",
    }


# =====================================================================
# Log in (handout §8)
# =====================================================================
def login(db: Session, payload: dict, request=None, *, background=None) -> dict:
    """Step 1: username + password + CAPTCHA. Emails the log-in OTP."""
    username = (payload.get("username") or "").strip()
    ip = activity_log.client_ip(request)

    # --- protection 5: the IP may already be blocked ---------------
    lockout_service.raise_if_ip_blocked(db, ip)
    # --- §8.3: the account may already be locked -------------------
    lockout_service.raise_if_locked(db, username)

    user = _find_user(db, username)
    password = payload.get("password") or ""

    if user is None or not verify_password(password, user.password_hash):
        failures, tier_event = lockout_service.register_failure(db, username, ip)
        ip_failures, ip_blocked = lockout_service.register_ip_failure(db, ip)
        activity_log.record(
            db,
            activity_log.LOGIN_FAILED,
            request=request,
            username_typed=username,
            user_id=user.id if user else None,
            details=f"failures={failures}",
        )
        if tier_event:
            activity_log.record(
                db,
                tier_event,
                request=request,
                username_typed=username,
                user_id=user.id if user else None,
                details=f"failures={failures}",
            )
            # An unknown username has no address to alert, and sending to
            # `user.email` on None used to crash the request with a 500.
            if user is not None:
                email_service.send_lockout_alert(
                    user.email,
                    failures=failures,
                    tier=int(tier_event[-1]),
                    occurred_at=_now_philippine(),
                    ip_address=ip,
                    user_agent=activity_log.client_agent(request),
                )
                activity_log.record(
                    db,
                    activity_log.ALERT_EMAIL_SENT,
                    request=request,
                    username_typed=username,
                    user_id=user.id,
                    details=tier_event,
                )
        if ip_blocked:
            activity_log.record(
                db,
                activity_log.IP_BLOCKED,
                request=request,
                username_typed=username,
                details=f"ip_failures={ip_failures}",
            )
        db.commit()
        if tier_event:
            # Just crossed a lockout threshold: answer with the lock and its
            # exact seconds, so the "retry in N s" countdown starts on the
            # 3rd failure instead of waiting for a 4th attempt.
            _, remaining = lockout_service.is_locked(db, username)
            raise ApiError(
                429,
                f"Account locked. Try again in {remaining} seconds.",
                code="ACCOUNT_LOCKED",
                errors={
                    "retry_after_seconds": [str(remaining)],
                    "attempts_remaining": ["0"],
                    "attempts_allowed": [str(lockout_service.attempts_allowed())],
                },
            )
        # The server owns the counter, so the client cannot inflate or reset
        # it. The wording is identical whether the username exists or not
        # (no enumeration); only the remaining-attempt number changes.
        left = lockout_service.attempts_remaining(failures)
        noun = "attempt" if left == 1 else "attempts"
        raise ApiError(
            401,
            f"{GENERIC_LOGIN_ERROR} You have {left} {noun} remaining.",
            code="AUTH",
            errors={
                "attempts_remaining": [str(left)],
                "attempts_allowed": [str(lockout_service.attempts_allowed())],
            },
        )

    if not user.is_active:
        raise ApiError(403, "This account has been deactivated.", code="FORBIDDEN")

    role = user.role_name or "customer"
    otp_required = role in OTP_REQUIRED_ROLES

    # An account that never verified cannot log in (§6.1). Admin and rider
    # never register, so the check applies only to the OTP roles.
    if otp_required and user.email_verified_at is None:
        raise ApiError(
            403,
            "Verify your email first. Use the verification code we sent you.",
            code="EMAIL_NOT_VERIFIED",
        )

    # Admin and rider sign in with the password + CAPTCHA alone: no code is
    # issued, so the session exists the moment the password checks out.
    if not otp_required:
        lockout_service.reset_failures(db, username or user.username or user.email)
        activity_log.record(
            db,
            activity_log.LOGIN_SUCCESS,
            request=request,
            username_typed=username,
            user_id=user.id,
            details=f"role={role} otp_skipped",
        )
        db.commit()
        return {
            "otp_required": False,
            "tokens": create_tokens(user.id, role),
            "user": serialize_me(user),
            "message": "Signed in.",
        }

    _, code = otp_service.issue(db, otp_service.LOGIN, user.email, user_id=user.id)
    otp_mailer.queue_otp_email(
        background,
        db,
        to_address=user.email,
        code=code,
        purpose=otp_service.LOGIN,
        user_id=user.id,
    )
    activity_log.record(
        db,
        activity_log.OTP_SENT,
        request=request,
        username_typed=username,
        user_id=user.id,
        details=f"purpose=login expires_in={OTP_EXPIRY_MINUTES}min",
    )
    db.commit()
    return {
        "otp_required": True,
        "email": _masked_email(user.email),
        "expires_in_minutes": OTP_EXPIRY_MINUTES,
        "forgot_password_available": True,
        "message": "We sent a 6-digit code to your email.",
        # When the client may ask for another one (handout §6.2 - a 60
        # second cooldown).
        "retry_after_seconds": OTP_RESEND_COOLDOWN_SECONDS,
        **({"dev_code": code} if email_service.expose_codes() else {}),
    }


def resend_otp(
    db: Session,
    purpose: str,
    username: str,
    request=None,
    *,
    background=None,
) -> dict:
    """Send another one-time code for an account.

    One function for all three flows (log-in, registration, password
    reset) so the cooldown, the resend limit and the audit trail are the
    same everywhere:

    * a 60 second cooldown between codes,
    * at most 3 codes per 15 minutes,
    * a new code cancels the previous one,
    * an unknown account gets the same answer as a known one, so this
      endpoint cannot be used to find out who has an account.
    """
    user = _find_user(db, username)
    if user is None:
        # Same answer for an unknown account (no enumeration).
        return {
            "sent": True,
            "message": "If that account exists, we sent a new code.",
            "retry_after_seconds": OTP_RESEND_COOLDOWN_SECONDS,
        }

    target = user.email
    wait = otp_service.cooldown_remaining(db, purpose, target)
    if wait > 0:
        raise ApiError(
            429,
            f"Please wait {wait} seconds before requesting another code.",
            code="OTP_COOLDOWN",
            errors={"retry_after_seconds": [str(wait)]},
        )

    # At most OTP_RESEND_LIMIT resends per window. The first code was not
    # a resend, so the total number of codes allowed is one more than the
    # limit.
    sent_count = otp_service.resend_count(db, purpose, target)
    if sent_count > OTP_RESEND_LIMIT:
        raise ApiError(
            429,
            "Too many codes requested. Try again in a few minutes.",
            code="OTP_RESEND_LIMIT",
        )

    _, code = otp_service.issue(db, purpose, target, user_id=user.id)
    otp_mailer.queue_otp_email(
        background,
        db,
        to_address=target,
        code=code,
        purpose=purpose,
        user_id=user.id,
    )

    activity_log.record(
        db,
        activity_log.OTP_SENT,
        request=request,
        username_typed=username,
        user_id=user.id,
        details=f"purpose={purpose} resent",
    )
    db.commit()
    return {
        "sent": True,
        "email": _masked_email(target),
        "expires_in_minutes": OTP_EXPIRY_MINUTES,
        "message": "We sent a new code.",
        "retry_after_seconds": OTP_RESEND_COOLDOWN_SECONDS,
        # Development convenience - the code is only echoed back when no
        # mail server is configured and this is not production.
        **({"dev_code": code} if email_service.expose_codes() else {}),
    }


def verify_login(db: Session, username: str, code: str, request=None) -> dict:
    """Step 2: the log-in OTP. Only now does the session exist."""
    user = _find_user(db, username)
    email = user.email if user else (username or "").strip().lower()
    try:
        otp_service.verify(db, otp_service.LOGIN, email, code)
    except ApiError:
        activity_log.record(
            db,
            activity_log.OTP_FAILED,
            request=request,
            username_typed=username,
            user_id=user.id if user else None,
            details="purpose=login",
        )
        db.commit()
        raise
    if user is None or not user.is_active:
        raise ApiError(401, GENERIC_LOGIN_ERROR, code="AUTH")

    lockout_service.reset_failures(db, username or user.username or user.email)
    activity_log.record(
        db,
        activity_log.LOGIN_SUCCESS,
        request=request,
        username_typed=username,
        user_id=user.id,
    )
    db.commit()
    return {
        "user": serialize_me(user),
        "tokens": create_tokens(user.id, user.role_name or "customer"),
        "message": "Signed in.",
    }


# =====================================================================
# Forgot / change password (handout §10, §11)
# =====================================================================
def forgot_password(db: Session, payload: dict, request=None, *, background=None) -> dict:
    """Identify the account, check one security answer, email a reset OTP."""
    username = (payload.get("username") or "").strip()
    ip = activity_log.client_ip(request)
    lockout_service.raise_if_ip_blocked(db, ip)
    lockout_service.raise_if_locked(db, username)

    answer = (payload.get("answer") or "").strip()
    confirm = (payload.get("confirm_answer") or "").strip()
    if answer != confirm:
        raise ApiError(
            400,
            "Your Answer and Re-enter Answer do not match.",
            errors={"confirm_answer": ["Your Answer and Re-enter Answer do not match."]},
            code="VALIDATION",
        )

    user = _find_user(db, username)
    question_number = int(payload.get("question_number") or 0)

    if user is None:
        # Never say "no such user" (§10). Behave exactly as if it did.
        activity_log.record(
            db,
            activity_log.RESET_REQUESTED,
            request=request,
            username_typed=username,
            details="unknown account",
        )
        db.commit()
        return {
            "sent": True,
            "email": _masked_email(None),
            "expires_in_minutes": OTP_EXPIRY_MINUTES,
            "message": "If that account exists, we sent a reset code.",
        }

    if not security_service.check_answer(
        db, user.id, question_number, normalize_answer(answer)
    ):
        # A wrong answer counts toward the same lockout as a log-in (§10).
        failures, tier_event = lockout_service.register_failure(db, username, ip)
        activity_log.record(
            db,
            activity_log.LOGIN_FAILED,
            request=request,
            username_typed=username,
            user_id=user.id,
            details="security answer wrong",
        )
        if tier_event:
            activity_log.record(
                db,
                tier_event,
                request=request,
                username_typed=username,
                user_id=user.id,
                details=f"failures={failures}",
            )
        db.commit()
        raise ApiError(401, GENERIC_LOGIN_ERROR, code="AUTH")

    _, code = otp_service.issue(db, otp_service.RESET, user.email, user_id=user.id)
    otp_mailer.queue_otp_email(
        background,
        db,
        to_address=user.email,
        code=code,
        purpose=otp_service.RESET,
        user_id=user.id,
    )
    activity_log.record(
        db,
        activity_log.RESET_REQUESTED,
        request=request,
        username_typed=username,
        user_id=user.id,
    )
    activity_log.record(
        db,
        activity_log.OTP_SENT,
        request=request,
        username_typed=username,
        user_id=user.id,
        details=f"purpose=reset expires_in={OTP_EXPIRY_MINUTES}min",
    )
    db.commit()
    return {
        "sent": True,
        "email": _masked_email(user.email),
        "expires_in_minutes": OTP_EXPIRY_MINUTES,
        "message": "We sent a password reset code to your email.",
        # When the client may ask for another code.
        "retry_after_seconds": OTP_RESEND_COOLDOWN_SECONDS,
        **({"dev_code": code} if email_service.expose_codes() else {}),
    }


def change_password(db: Session, payload: dict, request=None) -> dict:
    """Accept the reset OTP and set a new password."""
    code = (payload.get("code") or "").strip()
    password = payload.get("password") or ""
    confirm = payload.get("confirm_password") or ""
    validate_password_confirmation(password, confirm)
    validate_strong_password(password)

    # The reset OTP is bound to the email it was issued for.
    otp = db.scalar(
        select(OtpCode)
        .where(
            OtpCode.purpose == otp_service.RESET,
            OtpCode.used_at.is_(None),
        )
        .order_by(OtpCode.created_at.desc())
    )
    target = otp.target if otp is not None else None
    if target is None:
        raise ApiError(400, "Request a new reset code.", code="OTP_INVALID")

    user = db.scalar(select(User).where(User.email == target))
    if user is None:
        raise ApiError(400, "Request a new reset code.", code="OTP_INVALID")

    try:
        otp_service.verify(db, otp_service.RESET, target, code)
    except ApiError:
        activity_log.record(
            db,
            activity_log.OTP_FAILED,
            request=request,
            username_typed=user.username,
            user_id=user.id,
            details="purpose=reset",
        )
        db.commit()
        raise

    if security_service.password_reused(db, user.id, password):
        raise ApiError(
            400,
            "You cannot reuse a recent password.",
            errors={"password": ["You cannot reuse a recent password."]},
            code="PASSWORD_REUSED",
        )

    security_service.set_password(db, user, password)
    activity_log.record(
        db,
        activity_log.PASSWORD_CHANGED,
        request=request,
        username_typed=user.username,
        user_id=user.id,
        details="via reset",
    )
    email_service.send_password_changed_alert(
        user.email,
        occurred_at=_now_philippine(),
        ip_address=activity_log.client_ip(request),
        user_agent=activity_log.client_agent(request),
    )
    activity_log.record(
        db,
        activity_log.ALERT_EMAIL_SENT,
        request=request,
        username_typed=user.username,
        user_id=user.id,
        details="PASSWORD_CHANGED",
    )
    db.commit()
    return {"success": True, "message": "Successfully Change Password."}


def forgot_link_visible(failures: int) -> bool:
    """Whether the \"Forgot Password?\" link should show (handout §8.2)."""
    return failures >= FAILURES_BEFORE_FORGOT_LINK


def password_strength_label(password: str | None) -> str:
    """Weak / Medium / Strong for the client-side meter."""
    return password_strength(password)


def student_number() -> str:
    """Exposed for the documentation pages."""
    return STUDENT_NUMBER


def update_profile(db: Session, user: User, data: dict) -> dict:
    """Name / phone / email edits; the password needs the current one.

    The contact number is re-encrypted whenever it changes, and the old
    password is pushed into the history (handout §11).
    """
    new_email = data.get("email")
    if new_email and new_email != user.email:
        taken = db.scalar(
            select(User).where(User.email == new_email, User.id != user.id)
        )
        if taken:
            raise ApiError(409, "That email is already in use.", code="EMAIL_TAKEN")
        user.email = new_email

    if "full_name" in data and data["full_name"]:
        user.full_name = data["full_name"].strip()

    # --- IT 107 system fields -------------------------------------------
    # A customer's allergies can change, so they must be able to correct
    # them. Past orders keep the snapshot they were made with.
    if "cuisine_preference" in data:
        user.cuisine_preference = validate_cuisine(data.get("cuisine_preference"))
    if "allergies" in data:
        user.allergies = validate_allergies(data.get("allergies"))
    if "delivery_landmark" in data:
        user.delivery_landmark = validate_landmark(data.get("delivery_landmark"))

    if "phone" in data:
        phone = normalize_phone(data.get("phone"))
        if phone:
            user.phone = mask_phone(phone)
            user.phone_ciphertext = encrypt_field(phone)
            user.phone_index = blind_index(phone)
        else:
            user.phone = None
            user.phone_ciphertext = None
            user.phone_index = None

    current = data.get("current_password")
    new_password = data.get("new_password")
    if new_password:
        if not current or not verify_password(current, user.password_hash):
            raise ApiError(
                400,
                "Your current password is incorrect.",
                errors={"current_password": ["Your current password is incorrect."]},
                code="AUTH",
            )
        validate_strong_password(new_password)
        if security_service.password_reused(db, user.id, new_password):
            raise ApiError(
                400,
                "You cannot reuse a recent password.",
                errors={"new_password": ["You cannot reuse a recent password."]},
                code="PASSWORD_REUSED",
            )
        security_service.set_password(db, user, new_password)

    db.commit()
    db.refresh(user)
    return serialize_me(user)
