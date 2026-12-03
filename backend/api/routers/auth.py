"""Authentication endpoints - paths and payloads unchanged from the original API.

The log-in flow is now two steps (handout §8.1):

    POST /auth/login        username + password + CAPTCHA  -> sends an OTP
    POST /auth/login/verify username + 6-digit code        -> creates the session

Registration creates an *unverified* account and emails a verification
code (handout §6.1); recovery is username + CAPTCHA + security answer
followed by an OTP and the Change Password step (§10, §11).
"""
from __future__ import annotations

from fastapi import APIRouter, BackgroundTasks, Depends, Request, Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.security import REFRESH, decode_token
from ..core.seed_values import (
    IDLE_LOGOUT_ENABLED,
    IDLE_TIMEOUT_MINUTES,
    IDLE_TIMEOUT_SECONDS,
    IDLE_WARNING_MINUTES,
    IDLE_WARNING_SECONDS,
    OTP_EXPIRY_MINUTES,
)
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
    """Verify the CAPTCHA (handout §7.1 - server side).

    The CAPTCHA is mandatory: without an id and an answer the request is
    refused, so deleting the widget in the browser tools changes nothing.
    """
    captcha_id = payload.get("captcha_id")
    answer = payload.get("captcha")
    if not captcha_id or not answer:
        raise ApiError(400, "Captcha is required.", code="CAPTCHA_FAILED")
    if not captcha_store.check(captcha_id, answer):
        activity_log.record(
            get_db_from_request(request),
            activity_log.CAPTCHA_FAILED,
            request=request,
            username_typed=payload.get("username"),
        )
        raise ApiError(400, "Captcha answer is incorrect.", code="CAPTCHA_FAILED")


def get_db_from_request(request: Request) -> Session:
    """The request's database session (set by the dependency)."""
    return request.state.db


@router.get("/captcha")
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


@router.get("/session-policy")
def session_policy():
    """The seeded timers the client needs for its own countdowns.

    The idle timeout (with its one-minute warning, §8.4) and the OTP
    expiry (§6.2) come from the same seed file as the server's limits, so
    the Flutter client can never drift from the documented numbers.
    """
    enabled = IDLE_LOGOUT_ENABLED
    return {
        # When the switch is off the client is told "0", which it reads as
        # "no idle timeout".
        "idle_timeout_minutes": IDLE_TIMEOUT_MINUTES if enabled else 0,
        "idle_warning_minutes": IDLE_WARNING_MINUTES if enabled else 0,
        "idle_timeout_seconds": IDLE_TIMEOUT_SECONDS if enabled else 0,
        "idle_warning_seconds": IDLE_WARNING_SECONDS if enabled else 0,
        "otp_expiry_minutes": OTP_EXPIRY_MINUTES,
    }


@router.post("/register", status_code=201)
def register(
    payload: RegisterRequest,
    request: Request,
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """Create an account and email the verification code."""
    request.state.db = db
    return auth_service.register(
        db, payload.model_dump(), request=request, background=background
    )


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
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """Step 1 of the log-in: password check, then an OTP is emailed."""
    request.state.db = db
    _require_captcha(payload.model_dump(), request)
    return auth_service.login(
        db, payload.model_dump(), request=request, background=background
    )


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
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """Send another log-in code (60 s cooldown, 3 per 15 min)."""
    request.state.db = db
    return auth_service.resend_otp(
        db, otp_service.LOGIN, payload.username, request=request, background=background
    )


@router.post("/register/resend")
def resend_register_otp(
    payload: ResendOtpRequest,
    request: Request,
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """Send another registration code (60 s cooldown, 3 per 15 min)."""
    request.state.db = db
    return auth_service.resend_otp(
        db, otp_service.REGISTER, payload.username, request=request, background=background
    )


@router.post("/reset/resend")
def resend_reset_otp(
    payload: ResendOtpRequest,
    request: Request,
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """Send another password-reset code (60 s cooldown, 3 per 15 min)."""
    request.state.db = db
    return auth_service.resend_otp(
        db, otp_service.RESET, payload.username, request=request, background=background
    )


@router.post("/forgot-password")
def forgot_password(
    payload: ForgotPasswordRequest,
    request: Request,
    background: BackgroundTasks,
    db: Session = Depends(get_db),
):
    """Security question, then a reset code by email (handout §10)."""
    request.state.db = db
    _require_captcha(payload.model_dump(), request)
    return auth_service.forgot_password(
        db, payload.model_dump(), request=request, background=background
    )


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
    from ..db.models import User as UserModel

    user = db.get(UserModel, user_id)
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
