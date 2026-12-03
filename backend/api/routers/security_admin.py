"""Security monitoring dashboard (handout §13).

Read-only, admin-only. The endpoints never UPDATE or DELETE a log row -
rows are only ever added (§13.3). Every time an admin opens the
dashboard the visit itself is logged (``ADMIN_VIEWED_DASHBOARD``), and a
non-admin who asks for it is logged as ``ADMIN_ACCESS_DENIED`` (§13.1).

The dashboard shows the §13.2 elements:

1. today's summary cards
2. failed log-ins per hour (last 24 hours)
3. the top IP addresses with the most failures
4. the flags written by scripts/monitor.py
5. the latest events with filters
"""
from __future__ import annotations

from collections import Counter
from datetime import timedelta

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..db.base import utcnow
from ..db.models import ActivityLog, SecurityFlag, User
from ..db.session import get_db
from ..dependencies import get_current_user
from ..services import activity_log, lockout_service

router = APIRouter(prefix="/admin/security", tags=["admin-security"])


def admin_only(
    request: Request,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> User:
    """Admin-only, and a refused visit is itself logged (§13.1).

    A signed-in non-admin who asks for the dashboard is answered with
    "Access denied." and the attempt is appended to the activity log as
    ``ADMIN_ACCESS_DENIED`` - watching the logs is accountability, and the
    probe is itself watched.
    """
    if user.role_name != "admin":
        activity_log.record(
            db,
            activity_log.ADMIN_ACCESS_DENIED,
            request=request,
            username_typed=user.username or user.email,
            user_id=user.id,
            details="monitoring dashboard",
            commit=True,
        )
        raise ApiError(403, "Access denied.", code="FORBIDDEN")
    return user


def _log_dashboard_view(db: Session, request=None) -> None:
    """Watching the logs is itself logged - that is accountability."""
    activity_log.record(
        db,
        activity_log.ADMIN_VIEWED_DASHBOARD,
        request=request,
        details="monitoring dashboard opened",
    )
    db.commit()


@router.get("/dashboard")
def security_dashboard(
    request=None,
    db: Session = Depends(get_db),
    _: User = Depends(admin_only),
):
    """Today's summary cards (§13.2 element 1)."""
    _log_dashboard_view(db, request)
    today = utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    day_ago = utcnow() - timedelta(hours=24)

    def count(event_type: str, since) -> int:
        return db.scalar(
            select(func.count(ActivityLog.id)).where(
                ActivityLog.event_type == event_type,
                ActivityLog.created_at >= since,
            )
        ) or 0

    locked_now = db.scalar(
        select(func.count())
        .select_from(ActivityLog)
        .where(
            ActivityLog.event_type.in_(lockout_service.TIER_EVENTS),
            ActivityLog.created_at >= today,
        )
    ) or 0
    blocked_now = count(activity_log.IP_BLOCKED, today)
    alerts = count(activity_log.ALERT_EMAIL_SENT, today)

    return {
        "summary": {
            "successful_logins": count(activity_log.LOGIN_SUCCESS, today),
            "failed_logins": count(activity_log.LOGIN_FAILED, today),
            "accounts_locked_now": locked_now,
            "ips_blocked_now": blocked_now,
            "otps_sent": count(activity_log.OTP_SENT, today),
            "otps_failed": count(activity_log.OTP_FAILED, today),
            "alert_emails_sent": alerts,
            "registrations": count(activity_log.REGISTERED, today),
            "password_changes": count(activity_log.PASSWORD_CHANGED, today),
        },
        "generated_at": utcnow().isoformat(),
    }


@router.get("/failed-logins-per-hour")
def failed_logins_per_hour(
    db: Session = Depends(get_db),
    _: User = Depends(admin_only),
):
    """Failed log-ins per hour over the last 24 hours (§13.2 element 2)."""
    since = utcnow() - timedelta(hours=24)
    rows = db.execute(
        select(ActivityLog.created_at).where(
            ActivityLog.event_type == activity_log.LOGIN_FAILED,
            ActivityLog.created_at >= since,
        )
    ).all()
    buckets: Counter[str] = Counter()
    for (created_at,) in rows:
        buckets[created_at.strftime("%Y-%m-%d %H:00")] += 1

    hours = []
    start = since.replace(minute=0, second=0, microsecond=0)
    for index in range(24):
        moment = start + timedelta(hours=index)
        key = moment.strftime("%Y-%m-%d %H:00")
        hours.append({"hour": key, "count": buckets.get(key, 0)})
    return {"items": hours}


@router.get("/top-ips")
def top_ips(
    limit: int = Query(default=5, ge=1, le=50),
    db: Session = Depends(get_db),
    _: User = Depends(admin_only),
):
    """The IPs with the most failures in 24 hours, and whether each is blocked (§13.2 element 3)."""
    from ..db.models import IpBlock

    since = utcnow() - timedelta(hours=24)
    rows = db.execute(
        select(ActivityLog.ip_address, func.count(ActivityLog.id))
        .where(
            ActivityLog.event_type == activity_log.LOGIN_FAILED,
            ActivityLog.created_at >= since,
            ActivityLog.ip_address.isnot(None),
        )
        .group_by(ActivityLog.ip_address)
        .order_by(func.count(ActivityLog.id).desc())
        .limit(limit)
    ).all()

    blocked = {
        row.ip_address
        for row in db.scalars(select(IpBlock)).all()
        if row.blocked_until > utcnow()
    }
    return {
        "items": [
            {
                "ip_address": ip,
                "failures": count,
                "blocked": ip in blocked,
            }
            for ip, count in rows
        ]
    }


@router.get("/flags")
def security_flags(
    db: Session = Depends(get_db),
    _: User = Depends(admin_only),
):
    """The findings written by scripts/monitor.py (§13.2 element 4)."""
    rows = db.scalars(
        select(SecurityFlag).order_by(
            SecurityFlag.flag_date.desc(), SecurityFlag.id.desc()
        )
    ).all()
    return {
        "items": [
            {
                "id": row.id,
                "pattern": row.pattern,
                "severity": row.severity,
                "target": row.target,
                "summary": row.summary,
                "details": row.details,
                "flag_date": row.flag_date.isoformat(),
            }
            for row in rows
        ]
    }


@router.get("/activity")
def activity_events(
    event_type: str | None = Query(default=None),
    username: str | None = Query(default=None),
    ip_address: str | None = Query(default=None),
    since: str | None = Query(default=None),
    page: int = Query(default=1, ge=1),
    per_page: int = Query(default=50, ge=1, le=200),
    db: Session = Depends(get_db),
    _: User = Depends(admin_only),
):
    """The latest events with filters (§13.2 element 5)."""
    query = select(ActivityLog)
    if event_type:
        query = query.where(ActivityLog.event_type == event_type)
    if username:
        query = query.where(ActivityLog.username_typed.ilike(f"%{username}%"))
    if ip_address:
        query = query.where(ActivityLog.ip_address == ip_address)
    if since:
        try:
            from datetime import datetime

            start = datetime.fromisoformat(since)
            query = query.where(ActivityLog.created_at >= start)
        except ValueError:
            raise ApiError(400, "since must be an ISO date/time.")

    total = db.scalar(select(func.count()).select_from(query.subquery())) or 0
    rows = db.scalars(
        query.order_by(ActivityLog.created_at.desc(), ActivityLog.id.desc())
        .offset((page - 1) * per_page)
        .limit(per_page)
    ).all()

    return {
        "items": [
            {
                "id": row.id,
                "event_type": row.event_type,
                "username_typed": row.username_typed,
                "user_id": row.user_id,
                "ip_address": row.ip_address,
                "user_agent": row.user_agent,
                "details": row.details,
                "created_at": row.created_at.isoformat(),
            }
            for row in rows
        ],
        "total": total,
        "page": page,
        "per_page": per_page,
        "pages": max(1, (total + per_page - 1) // per_page),
    }


@router.get("/event-types")
def event_types(
    db: Session = Depends(get_db),
    _: User = Depends(admin_only),
):
    """The event types the dashboard can filter by."""
    return {"items": list(activity_log.ALL_EVENT_TYPES)}
