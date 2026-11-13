"""Password hashing + JWT issue/verify.

Password hashes stay bcrypt-compatible with those created by the original
backend, so the existing `users.password_hash` rows keep working.
"""
from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone
from typing import Any

import bcrypt
import jwt

from .config import get_settings
from .exceptions import ApiError

ACCESS = "access"
REFRESH = "refresh"


# ---- passwords -------------------------------------------------------
def hash_password(plain: str) -> str:
    """bcrypt hash. The cost factor comes from the settings (12).

    The tests lower it (BCRYPT_ROUNDS=4) - the cost factor is a
    brute-force defence, not a correctness property, so the suite does
    not need to pay for it 3 000 times over.
    """
    return bcrypt.hashpw(
        plain.encode("utf-8"),
        bcrypt.gensalt(rounds=get_settings().bcrypt_rounds),
    ).decode("utf-8")


def verify_password(plain: str, hashed: str | None) -> bool:
    try:
        return bcrypt.checkpw(plain.encode("utf-8"), (hashed or "").encode("utf-8"))
    except (ValueError, TypeError):
        return False


# ---- tokens ----------------------------------------------------------
def _now() -> datetime:
    return datetime.now(timezone.utc)


def _encode(user_id: int, role: str, token_type: str, expires: timedelta) -> str:
    settings = get_settings()
    now = _now()
    payload: dict[str, Any] = {
        "sub": str(user_id),
        "role": role,
        "type": token_type,
        "iss": settings.jwt_issuer,
        "iat": int(now.timestamp()),
        "nbf": int(now.timestamp()),
        "exp": int((now + expires).timestamp()),
        "jti": uuid.uuid4().hex,
    }
    return jwt.encode(payload, settings.jwt_secret_key, algorithm="HS256")


def create_tokens(user_id: int, role: str) -> dict:
    settings = get_settings()
    return {
        "access_token": _encode(
            user_id, role, ACCESS, timedelta(minutes=settings.jwt_access_minutes)
        ),
        "refresh_token": _encode(
            user_id, role, REFRESH, timedelta(days=settings.jwt_refresh_days)
        ),
        "token_type": "bearer",
    }


def create_access_token(user_id: int, role: str) -> str:
    settings = get_settings()
    return _encode(
        user_id, role, ACCESS, timedelta(minutes=settings.jwt_access_minutes)
    )


def decode_token(token: str, expected_type: str) -> dict:
    settings = get_settings()
    try:
        payload = jwt.decode(
            token,
            settings.jwt_secret_key,
            algorithms=["HS256"],
            issuer=settings.jwt_issuer,
            options={"require": ["exp", "sub", "type"]},
        )
    except jwt.ExpiredSignatureError as exc:
        raise ApiError(401, "Session expired. Please sign in again.", code="AUTH") from exc
    except jwt.InvalidTokenError as exc:
        raise ApiError(401, "Invalid token. Please sign in again.", code="AUTH") from exc

    if payload.get("type") != expected_type:
        raise ApiError(401, "Invalid token for this operation.", code="AUTH")
    return payload
