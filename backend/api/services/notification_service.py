"""In-app notification inbox (customer / owner / rider / admin).

Everything lands here instead of push/email: order progress, cancellations,
"new order" calls for the kitchen, rider-needed alerts for admins.

``notify`` dedupes on (user, order, title) so retries and the maintenance
loop can call it repeatedly without spamming one user with copies.
"""
from __future__ import annotations

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..db.models import Notification, User

DEFAULT_LIMIT = 50


def notify(
    db: Session,
    user_id: int | None,
    title: str,
    body: str | None = None,
    *,
    order_id: int | None = None,
    dedupe: bool = True,
) -> Notification | None:
    """Create one inbox row. Deduped per (user_id, order_id, title) so
    pollers/maintenance can safely re-run."""
    if user_id is None:
        return None
    if dedupe:
        existing = db.scalar(
            select(Notification)
            .where(
                Notification.user_id == user_id,
                Notification.order_id == order_id
                if order_id is not None
                else Notification.order_id.is_(None),
                Notification.title == title,
            )
            .limit(1)
        )
        if existing:
            return existing
    notification = Notification(
        user_id=user_id, title=title, body=(body or "")[:500] or None,
        order_id=order_id,
    )
    db.add(notification)
    return notification


def notify_many(db: Session, user_ids, title: str, body: str | None = None,
                *, order_id: int | None = None, dedupe: bool = True) -> list:
    out = []
    for uid in dict.fromkeys(uid for uid in user_ids if uid is not None):
        out.append(
            notify(db, uid, title, body, order_id=order_id, dedupe=dedupe)
        )
    return out


def has_notification(
    db: Session, *, order_id: int, title: str
) -> bool:
    """True when one (order, title) notification already exists — used by
    the maintenance loop's alert-once rule."""
    return (
        db.scalar(
            select(Notification.id)
            .where(Notification.order_id == order_id, Notification.title == title)
            .limit(1)
        )
        is not None
    )


def unread_count(db: Session, user: User) -> int:
    return db.scalar(
        select(func.count(Notification.id)).where(
            Notification.user_id == user.id, Notification.is_read.is_(False)
        )
    ) or 0


def list_for(db: Session, user: User, *, unread_only: bool = False,
             order_id: int | None = None) -> list[Notification]:
    query = select(Notification).where(Notification.user_id == user.id)
    if unread_only:
        query = query.where(Notification.is_read.is_(False))
    if order_id is not None:
        query = query.where(Notification.order_id == order_id)
    return list(
        db.scalars(
            query.order_by(Notification.created_at.desc(), Notification.id.desc())
            .limit(DEFAULT_LIMIT)
        ).all()
    )


def serialize_notification(n: Notification) -> dict:
    from ..serializers import timestamp

    return {
        "id": n.id,
        "title": n.title,
        "body": n.body,
        "order_id": n.order_id,
        "is_read": n.is_read,
        "created_at": timestamp(n.created_at),
    }


def mark_read(db: Session, user: User, notification_id: int) -> Notification:
    notification = db.get(Notification, notification_id)
    if not notification or notification.user_id != user.id:
        raise ApiError(404, "Notification not found.")
    notification.is_read = True
    db.commit()
    db.refresh(notification)
    return notification


def mark_all_read(db: Session, user: User) -> int:
    notifications = db.scalars(
        select(Notification).where(
            Notification.user_id == user.id, Notification.is_read.is_(False)
        )
    ).all()
    for notification in notifications:
        notification.is_read = True
    db.commit()
    return len(notifications)
