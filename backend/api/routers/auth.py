"""Authentication endpoints - paths and payloads unchanged from the original API.

The log-in flow is now two steps (handout §8.1):

    POST /auth/login        username + password + CAPTCHA  -> sends an OTP
    POST /auth/login/verify username + 6-digit code        -> creates the session

Registration creates an *unverified* account and emails a verification
code (handout §6.1); recovery is username + CAPTCHA + security answer
followed by an OTP and the Change Password step (§10, §11).
"""
from __future__ import annotations

from fastapi import APIRouter, Depends, Request, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.security import REFRESH, decode_token
from ..db.models import User
from ..db.session import get_db
from ..dependencies import get_current_user
from ..schemas import (
    CaptchaRequest,
    ChangePasswordRequest,
    ForgotPasswordRequest,
    LoginRequest,
    OtpVerifyRequest,
    RegisterRequest,
    ResendOtpRequest,
)
from ..serializers import serialize_me
from ..services import activity_log, auth_service, captcha_service, otp_service
from ..services.captcha_service import captcha_store

router = APIRouter(prefix="/auth", tags=["auth"])

refresh_bearer = HTTPBearer(auto_error=False)


def _require_captcha(payload: dict, request: Request) -> None:
    """Verify the CAPTCHA (handout §7.1 - server side)."""
    captcha_id = payload.get("captcha_id")
    answer = payload.get("captcha")
    if captcha_id:
        if not captcha_store.check(captcha_id, answer):
            activity_log.record(
                get_db_from_request(request),
                activity_log.CAPTCHA_FAILED,
                request=request,
                username_typed=payload.get("username"),
            )
            raise ApiError(400, "Captcha answer is incorrect.", code="CAPTCHA_FAILED")
        return
    # The legacy forms carried the answer in the session header.
    expected = request.headers.get("x-captcha")
    if expected and (answer or "").strip().lower() != expected.strip().lower():
        raise ApiError(400, "Captcha answer is incorrect.", code="CAPTCHA_FAILED")


def get_db_from_request(request: Request) -> Session:
    """The request's database session (set by the dependency)."""
    return request.state.db


@router.post("/captcha")
def captcha(request: Request):
    """Hand out a fresh CAPTCHA image (handout §7.1)."""
    captcha_id, _code, png = captcha_store.issue()
    return Response(
        content=png,
        media_type="image/png",
        headers={
            "X-Captcha-Id": captcha_id,
            "Cache-Control": "no-store",
        },
    )


@router.post("/register", status_code=201)
def register(
    payload: RegisterRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Create an account and email the verification code."""
    request.state.db = db
    return auth_service.register(db, payload.model_dump(), request=request)


@router.post("/register/verify")
def verify_registration(
    payload: OtpVerifyRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Accept the registration code and activate the account."""
    request.state.db = db
    return auth_service.verify_registration(
        db, payload.username, payload.code, request=request
    )


@router.post("/login")
def login(
    payload: LoginRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Step 1 of the log-in: password check, then an OTP is emailed."""
    request.state.db = db
    _require_captcha(payload.model_dump(), request)
    return auth_service.login(db, payload.model_dump(), request=request)


@router.post("/login/verify")
def verify_login(
    payload: OtpVerifyRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Step 2 of the log-in: the emailed code creates the session."""
    request.state.db = db
    return auth_service.verify_login(
        db, payload.username, payload.code, request=request
    )


@router.post("/login/resend")
def resend_login_otp(
    payload: ResendOtpRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Resend the log-in code (60 s cooldown, 3 per 15 min)."""
    request.state.db = db
    user = auth_service._find_user(db, payload.username)
    if user is None:
        # Same answer for an unknown account (no enumeration).
        return {
            "sent": True,
            "message": "If that account exists, we sent a new code.",
        }
    from ..db.models import OtpCode
    from sqlalchemy import select

    latest = db.scalar(
        select(OtpCode)
        .where(OtpCode.purpose == otp_service.LOGIN, OtpCode.target == user.email)
        .order_by(OtpCode.created_at.desc())
    )
    allowed, wait = otp_service.resend_allowed(latest)
    if not allowed:
        raise ApiError(
            429,
            f"Please wait {wait} seconds before requesting another code.",
            code="OTP_COOLDOWN",
        )
    _, code = otp_service.issue(db, otp_service.LOGIN, user.email, user_id=user.id)
    from ..services import email_service

    email_service.send_login_otp(user.email, code)
    activity_log.record(
        db,
        activity_log.OTP_SENT,
        request=request,
        username_typed=payload.username,
        user_id=user.id,
        details="purpose=login resent",
    )
    db.commit()
    return {"sent": True, "message": "We sent a new code."}


@router.post("/forgot-password")
def forgot_password(
    payload: ForgotPasswordRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Security question, then a reset code by email (handout §10)."""
    request.state.db = db
    _require_captcha(payload.model_dump(), request)
    return auth_service.forgot_password(db, payload.model_dump(), request=request)


@router.post("/change-password")
def change_password(
    payload: ChangePasswordRequest,
    request: Request,
    db: Session = Depends(get_db),
):
    """Set a new password with the reset code (handout §11)."""
    request.state.db = db
    return auth_service.change_password(db, payload.model_dump(), request=request)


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
    from ..services.auth_service import _find_user

    user = _find_user(db, str(user_id))
    if user is None:
        raise ApiError(401, "Account no longer exists.", code="AUTH")
    if not user.is_active:
        raise ApiError(403, "This account has been deactivated.", code="FORBIDDEN")
    from ..core.security import create_access_token

    return {
        "access_token": create_access_token(user.id, user.role_name or "customer"),
        "token_type": "bearer",
    }


@router.get("/me")
def me(user: User = Depends(get_current_user)):
    # Wrapped in "user": the Flutter AuthRepository reads data["user"].
    return {"user": serialize_me(user)}


@router.post("/logout")
def logout(_: User = Depends(get_current_user)):
    # Stateless JWT: the client drops its tokens.
    return {"success": True, "message": "Signed out."}


@router.get("/security-questions")
def security_questions(db: Session = Depends(get_db)):
    """The three seeded questions shown at registration (handout §5)."""
    from ..services.security_service import questions_for_seed

    return {
        "questions": [
            {"number": number, "question": text}
            for number, text in questions_for_seed()
        ]
    }
