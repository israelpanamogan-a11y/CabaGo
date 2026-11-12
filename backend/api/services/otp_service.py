"""One-time passwords for registration, log-in and password reset (§6).

Rules implemented (handout §6.2):

* six digits from a secure random source (``secrets``, never ``random``)
* stored hashed, with its purpose, expiry time and attempt counter
* expires after the seeded number of minutes (4 for student 241-00864)
* three wrong entries cancel the code
* single use - requesting a new one cancels the previous one
* "Resend OTP" has a 60 second cooldown and at most 3 resends per
  15 minutes
"""
from __future__ import annotations

import secrets
from datetime import timedelta

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.seed_values import (
    OTP_EXPIRY_MINUTES,
    OTP_LENGTH,
    OTP_MAX_ATTEMPTS,
    OTP_RESEND_COOLDOWN_SECONDS,
    OTP_RESEND_LIMIT,
    OTP_RESEND_WINDOW_MINUTES,
)
from ..db.base import utcnow
from ..db.models import OtpCode

REGISTER = "register"
LOGIN = "login"
RESET = "reset"


def _hash_code(code: str) -> str:
    """Hash the OTP so a database dump never reveals a live code."""
    from ..core.security import hash_password

    return hash_password(code)


def generate_code() -> str:
    """A six-digit code from a cryptographically secure source."""
    upper = 10 ** OTP_LENGTH
    return f"{secrets.randbelow(upper):0{OTP_LENGTH}d}"


def issue(
    db: Session,
    purpose: str,
    target: str,
    *,
    user_id: int | None = None,
) -> tuple[OtpCode, str]:
    """Create a new OTP, cancelling any previous one for the same target.

    Returns the row and the plain code - the caller emails it and never
    stores it.
    """
    # Single use + "requesting a new OTP cancels the previous one".
    for old in db.scalars(
        select(OtpCode).where(
            OtpCode.purpose == purpose,
            OtpCode.target == target,
            OtpCode.used_at.is_(None),
        )
    ).all():
        old.used_at = utcnow()

    code = generate_code()
    row = OtpCode(
        code_hash=_hash_code(code),
        purpose=purpose,
        target=target,
        user_id=user_id,
        expires_at=utcnow() + timedelta(minutes=OTP_EXPIRY_MINUTES),
        attempts=0,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return row, code


def resend_allowed(row: OtpCode | None) -> tuple[bool, int]:
    """Whether another code may be sent, and the seconds still to wait."""
    if row is None:
        return True, 0
    age = (utcnow() - row.created_at).total_seconds()
    cooldown = OTP_RESEND_COOLDOWN_SECONDS - age
    if cooldown > 0:
        return False, int(cooldown) + 1
    return True, 0


def latest_code(db: Session, purpose: str, target: str) -> OtpCode | None:
    """The most recent code issued for this purpose and target."""
    return db.scalar(
        select(OtpCode)
        .where(OtpCode.purpose == purpose, OtpCode.target == target)
        .order_by(OtpCode.created_at.desc())
    )


def cooldown_remaining(db: Session, purpose: str, target: str) -> int:
    """Seconds the caller must wait before another code may be sent.

    Zero means "you can resend right now". The client uses this to run
    its countdown, so the timer is the server's decision and not the
    phone's idea of it.
    """
    allowed, wait = resend_allowed(latest_code(db, purpose, target))
    return 0 if allowed else wait


def resend_count(db: Session, purpose: str, target: str) -> int:
    """How many codes were issued for this target inside the window."""
    since = utcnow() - timedelta(minutes=OTP_RESEND_WINDOW_MINUTES)
    return db.scalar(
        select(func.count())
        .select_from(OtpCode)
        .where(
            OtpCode.purpose == purpose,
            OtpCode.target == target,
            OtpCode.created_at >= since,
        )
    ) or 0


def verify(
    db: Session,
    purpose: str,
    target: str,
    code: str | None,
) -> OtpCode:
    """Check a submitted code.

    Raises ``ApiError`` when the code is wrong, expired, cancelled or the
    attempt budget is spent. On success the code is marked used, so it can
    never be replayed.
    """
    if not code or not code.strip():
        raise ApiError(400, "Enter the 6-digit code.", code="VALIDATION")

    row = db.scalar(
        select(OtpCode)
        .where(
            OtpCode.purpose == purpose,
            OtpCode.target == target,
            OtpCode.used_at.is_(None),
        )
        .order_by(OtpCode.created_at.desc())
    )
    if row is None:
        raise ApiError(400, "No active code. Request a new one.", code="OTP_INVALID")

    if row.expires_at < utcnow():
        row.used_at = utcnow()
        db.commit()
        raise ApiError(400, "That code has expired. Request a new one.", code="OTP_EXPIRED")

    if row.attempts >= OTP_MAX_ATTEMPTS:
        row.used_at = utcnow()
        db.commit()
        raise ApiError(
            400,
            "Too many wrong entries. Request a new code.",
            code="OTP_CANCELLED",
        )

    from ..core.security import verify_password

    if not verify_password(code.strip(), row.code_hash):
        row.attempts += 1
        db.commit()
        remaining = max(0, OTP_MAX_ATTEMPTS - row.attempts)
        if row.attempts >= OTP_MAX_ATTEMPTS:
            row.used_at = utcnow()
            db.commit()
        raise ApiError(
            400,
            "That code is incorrect."
            + (f" {remaining} attempt(s) left." if remaining else " Request a new code."),
            code="OTP_INVALID",
        )

    row.used_at = utcnow()
    db.commit()
    return row


def purge_expired(db: Session) -> int:
    """Housekeeping: mark old codes used. Returns the number touched."""
    rows = db.scalars(
        select(OtpCode).where(
            OtpCode.used_at.is_(None),
            OtpCode.expires_at < utcnow() - timedelta(hours=1),
        )
    ).all()
    for row in rows:
        row.used_at = utcnow()
    if rows:
        db.commit()
    return len(rows)
