"""Append-only security activity log (handout §13.4).

Every security-relevant event is written here with the time, the IP and
the browser that caused it. The dashboard and ``scripts/monitor.py`` read
these rows; nothing ever updates or deletes them.

The event names are the ones listed in handout §13.4 so the monitoring
script and the dashboard can rely on them:

    REGISTERED, ACCOUNT_VERIFIED, LOGIN_SUCCESS, LOGIN_FAILED,
    OTP_SENT, OTP_FAILED, LOCKOUT_TIER_1/2/3, IP_BLOCKED,
    ALERT_EMAIL_SENT, RESET_REQUESTED, PASSWORD_CHANGED,
    CAPTCHA_FAILED, CSRF_REJECTED, ADMIN_VIEWED_DASHBOARD,
    ADMIN_ACCESS_DENIED
"""
from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db.models import ActivityLog, User

# --- event types (handout §13.4) --------------------------------------
REGISTERED = "REGISTERED"
ACCOUNT_VERIFIED = "ACCOUNT_VERIFIED"
LOGIN_SUCCESS = "LOGIN_SUCCESS"
LOGIN_FAILED = "LOGIN_FAILED"
OTP_SENT = "OTP_SENT"
OTP_FAILED = "OTP_FAILED"
LOCKOUT_TIER_1 = "LOCKOUT_TIER_1"
LOCKOUT_TIER_2 = "LOCKOUT_TIER_2"
LOCKOUT_TIER_3 = "LOCKOUT_TIER_3"
IP_BLOCKED = "IP_BLOCKED"
ALERT_EMAIL_SENT = "ALERT_EMAIL_SENT"
RESET_REQUESTED = "RESET_REQUESTED"
PASSWORD_CHANGED = "PASSWORD_CHANGED"
CAPTCHA_FAILED = "CAPTCHA_FAILED"
CSRF_REJECTED = "CSRF_REJECTED"
ADMIN_VIEWED_DASHBOARD = "ADMIN_VIEWED_DASHBOARD"
ADMIN_ACCESS_DENIED = "ADMIN_ACCESS_DENIED"

ALL_EVENT_TYPES = (
    REGISTERED,
    ACCOUNT_VERIFIED,
    LOGIN_SUCCESS,
    LOGIN_FAILED,
    OTP_SENT,
    OTP_FAILED,
    LOCKOUT_TIER_1,
    LOCKOUT_TIER_2,
    LOCKOUT_TIER_3,
    IP_BLOCKED,
    ALERT_EMAIL_SENT,
    RESET_REQUESTED,
    PASSWORD_CHANGED,
    CAPTCHA_FAILED,
    CSRF_REJECTED,
    ADMIN_VIEWED_DASHBOARD,
    ADMIN_ACCESS_DENIED,
)


def client_ip(request) -> str | None:
    """The caller's IP address.

    ``X-Forwarded-For`` is honoured because the app may sit behind a
    reverse proxy; the first entry is the original client.
    """
    if request is None:
        return None
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()[:45]
    if request.client and request.client.host:
        return request.client.host[:45]
    return None


def client_agent(request) -> str | None:
    """The browser / device string, truncated to the column width."""
    if request is None:
        return None
    agent = request.headers.get("user-agent")
    return agent[:255] if agent else None


def record(
    db: Session,
    event_type: str,
    *,
    request=None,
    username_typed: str | None = None,
    user_id: int | None = None,
    details: str | None = None,
    commit: bool = False,
) -> ActivityLog:
    """Append one event. The caller decides when to commit."""
    row = ActivityLog(
        event_type=event_type,
        username_typed=(username_typed or None) and username_typed[:120],
        user_id=user_id,
        ip_address=client_ip(request),
        user_agent=client_agent(request),
        details=(details or None) and details[:500],
    )
    db.add(row)
    if commit:
        db.commit()
    return row


def find_user_id(db: Session, username: str | None) -> int | None:
    """Resolve a username to a user id without revealing whether it exists."""
    if not username:
        return None
    user = db.scalar(select(User).where(User.username == username.strip()))
    if user is None:
        user = db.scalar(
            select(User).where(User.email == username.strip().lower())
        )
    return user.id if user else None
