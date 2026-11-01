"""Shared FastAPI dependencies: auth, roles, optional auth."""
from __future__ import annotations

from typing import Callable

from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from .core.exceptions import ApiError
from .core.security import ACCESS, decode_token
from .db.models import User
from .db.session import get_db

bearer = HTTPBearer(auto_error=False)


def _load_user(db: Session, token: str) -> User:
    payload = decode_token(token, ACCESS)
    try:
        user_id = int(payload.get("sub", ""))
    except (TypeError, ValueError):
        raise ApiError(401, "Invalid token. Please sign in again.", code="AUTH")
    user = db.get(User, user_id)
    if not user:
        raise ApiError(401, "Account no longer exists.", code="AUTH")
    if not user.is_active:
        raise ApiError(403, "This account has been deactivated.", code="FORBIDDEN")
    return user


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None:
        raise ApiError(401, "Authentication required.", code="AUTH")
    return _load_user(db, credentials.credentials)


def get_optional_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer),
    db: Session = Depends(get_db),
) -> User | None:
    """Public endpoints stay public; a valid bearer token adds owner context.

    An invalid/expired token is ignored here (anonymous browsing), matching
    the legacy optional-JWT behaviour on the public menu endpoint.
    """
    if credentials is None:
        return None
    try:
        return _load_user(db, credentials.credentials)
    except ApiError:
        return None


def require_roles(*roles: str) -> Callable[..., User]:
    def dependency(user: User = Depends(get_current_user)) -> User:
        if user.role_name not in roles:
            raise ApiError(
                403, "You don't have permission to do that.", code="FORBIDDEN"
            )
        return user

    return dependency
