"""Authentication: registration, login, refresh, profile updates."""
from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.security import create_access_token, create_tokens, hash_password, verify_password
from ..core.validators import normalize_phone, validate_email, validate_password
from ..db.models import Address, Role, User
from ..serializers import serialize_me
from . import address_service


def _tokens(user: User) -> dict:
    return create_tokens(user.id, user.role_name or "customer")


def register(db: Session, payload: dict) -> dict:
    """Create a customer account + optional first address. Returns tokens."""
    full_name = (payload.get("full_name") or "").strip()
    email = validate_email(payload.get("email"))
    phone = normalize_phone(payload.get("phone"))
    password = payload.get("password") or ""
    confirm = payload.get("confirm_password") or ""

    if not full_name:
        raise ApiError(
            400,
            "Please enter your full name.",
            errors={"full_name": ["required"]},
            code="VALIDATION",
        )
    validate_password(password)
    if password != confirm:
        raise ApiError(
            400,
            "Passwords do not match.",
            errors={"confirm_password": ["Passwords do not match."]},
            code="VALIDATION",
        )

    if db.scalar(select(User).where(User.email == email)):
        raise ApiError(
            409,
            "An account with that email already exists. Please sign in.",
            errors={"email": ["An account with that email already exists."]},
            code="EMAIL_TAKEN",
        )

    role = db.scalar(select(Role).where(Role.name == "customer"))
    if not role:
        raise ApiError(500, "Customer role is not configured.")

    user = User(
        full_name=full_name,
        email=email,
        phone=phone,
        role_id=role.id,
        password_hash=hash_password(password),
    )
    db.add(user)
    db.flush()

    street = (payload.get("address") or "").strip()
    if street:
        barangay = address_service.cabadbaran_barangay(db, payload.get("barangay"))
        db.add(
            Address(
                user_id=user.id,
                label="Home",
                street=street,
                barangay=barangay.name,
                city="Cabadbaran City",
                is_default=True,
            )
        )

    db.commit()
    db.refresh(user)
    return {"user": serialize_me(user), "tokens": _tokens(user)}


def login(db: Session, email: str, password: str) -> dict:
    user = db.scalar(
        select(User).where(User.email == (email or "").strip().lower())
    )
    if not user or not verify_password(password, user.password_hash):
        raise ApiError(401, "Invalid email or password.", code="AUTH")
    if not user.is_active:
        raise ApiError(403, "This account has been deactivated.", code="FORBIDDEN")
    return {"user": serialize_me(user), "tokens": _tokens(user)}


def refresh(db: Session, user_id: int) -> dict:
    user = db.get(User, user_id)
    if not user:
        raise ApiError(401, "Account no longer exists.", code="AUTH")
    if not user.is_active:
        raise ApiError(403, "This account has been deactivated.", code="FORBIDDEN")
    return {
        "access_token": create_access_token(user.id, user.role_name or "customer"),
        "token_type": "bearer",
    }


def me(user: User) -> dict:
    return serialize_me(user)


def update_profile(db: Session, user: User, data: dict) -> dict:
    """Name/phone/email edits; password change requires current password."""
    new_email = data.get("email")
    if new_email and new_email != user.email:
        taken = db.scalar(
            select(User).where(User.email == new_email, User.id != user.id)
        )
        if taken:
            raise ApiError(409, "That email is already in use.", code="EMAIL_TAKEN")
        user.email = new_email

    if data.get("full_name"):
        user.full_name = data["full_name"].strip()
    if data.get("phone"):
        user.phone = normalize_phone(data["phone"])

    if data.get("new_password"):
        if not verify_password(data.get("current_password") or "", user.password_hash):
            raise ApiError(
                400,
                "Your current password is incorrect.",
                errors={"current_password": ["incorrect"]},
                code="VALIDATION",
            )
        validate_password(data["new_password"])
        user.password_hash = hash_password(data["new_password"])

    db.commit()
    db.refresh(user)
    return serialize_me(user)
