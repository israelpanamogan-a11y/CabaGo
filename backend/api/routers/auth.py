"""Authentication endpoints — paths and payloads unchanged from the original API."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.rate_limit import login_limiter
from ..core.security import REFRESH, decode_token
from ..db.session import get_db
from ..dependencies import get_current_user
from ..db.models import User
from ..schemas import LoginRequest, RegisterRequest
from ..services import auth_service

router = APIRouter(prefix="/auth", tags=["auth"])

refresh_bearer = HTTPBearer(auto_error=False)


@router.post("/register", status_code=201)
def register(payload: RegisterRequest, db: Session = Depends(get_db)):
    """Create a customer account → 201 with tokens."""
    return auth_service.register(db, payload.model_dump())


@router.post("/login")
def login(
    payload: LoginRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    login_limiter.check(request, extra=payload.email)
    return auth_service.login(db, payload.email, payload.password)


@router.post("/refresh")
def refresh(
    credentials: HTTPAuthorizationCredentials | None = Depends(refresh_bearer),
    db: Session = Depends(get_db),
):
    """Exchange a valid refresh token for a new access token."""
    if credentials is None:
        raise ApiError(401, "Authentication required.", code="AUTH")
    try:
        payload = decode_token(credentials.credentials, REFRESH)
        user_id = int(payload.get("sub", ""))
    except (TypeError, ValueError):
        raise ApiError(401, "Invalid token. Please sign in again.", code="AUTH")
    return auth_service.refresh(db, user_id)


@router.get("/me")
def me(user: User = Depends(get_current_user)):
    # Wrapped in "user": the Flutter AuthRepository reads data["user"].
    return {"user": auth_service.me(user)}


@router.post("/logout")
def logout(_: User = Depends(get_current_user)):
    # Stateless JWT: the client drops its tokens.
    return {"success": True, "message": "Signed out."}
