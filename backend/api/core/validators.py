"""Field validators shared by schemas and services (unchanged business rules)."""
from __future__ import annotations

import re

from .exceptions import ApiError

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
PH_MOBILE_RE = re.compile(r"^(?:09\d{9}|\+639\d{9})$")


def validate_email(email: str | None) -> str:
    value = (email or "").strip().lower()
    if not EMAIL_RE.match(value):
        raise ApiError(
            400,
            "Please enter a valid email address.",
            errors={"email": ["invalid format"]},
            code="VALIDATION",
        )
    return value


def normalize_phone(phone: str | None) -> str | None:
    if not phone:
        return None
    value = re.sub(r"[\s\-()]", "", phone.strip())
    if not PH_MOBILE_RE.match(value):
        raise ApiError(
            400,
            "Please enter a valid Philippine mobile number (09XX XXX XXXX).",
            errors={"phone": ["invalid format"]},
            code="VALIDATION",
        )
    return "+63" + value[1:] if value.startswith("09") else value


def validate_password(password: str | None) -> None:
    if len(password or "") < 8:
        raise ApiError(
            400,
            "Password must be at least 8 characters long.",
            errors={"password": ["at least 8 characters"]},
            code="VALIDATION",
        )
    if not re.search(r"\d", password or ""):
        raise ApiError(
            400,
            "Password must include at least one number.",
            errors={"password": ["needs a number"]},
            code="VALIDATION",
        )
