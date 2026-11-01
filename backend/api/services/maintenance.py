"""Scheduled maintenance: order auto-cancel + stuck-order alerts.

Runs from a daemon thread started by `api.main.create_app` (single uvicorn
worker assumption — see run.py). Every step is idempotent so it can run at
any interval:

* ``cancel_stale_pending``   — pending orders past ``accept_by`` are
  auto-cancelled with a clear reason; the customer is notified and the
  action lands in the audit trail.
* ``alert_unclaimed_ready``  — ready_for_pickup orders that no rider has
  claimed within ``order_pickup_timeout_min`` produce one deduped admin
  notification each.
"""
from __future__ import annotations

import logging
import threading
import time
from datetime import timedelta

from sqlalchemy import select

from ..core.config import get_settings
from ..db.base import utcnow
from ..db.models import Notification, Order, OrderStatusHistory, User
from . import audit, notification_service
from .cart_service import get_setting
from .order_service import cancel_order

logger = logging.getLogger("cabago.maintenance")


def _int_setting(db, key: str, default: int) -> int:
    try:
        return int(float(get_setting(db, key, str(default))))
    except (TypeError, ValueError):
        return default


def _admin_ids(db) -> list[int]:
    return list(
        db.scalars(
            select(User.id)
            .where(User.role.has(name="admin"), User.is_active.is_(True))
            .order_by(User.id)
        ).all()
    )


def _first_admin(db) -> User | None:
    return db.scalars(
        select(User)
        .where(User.role.has(name="admin"), User.is_active.is_(True))
        .order_by(User.id)
        .limit(1)
    ).first()


def cancel_stale_pending(db) -> list[Order]:
    """Auto-cancel pending orders whose acceptance deadline passed."""
    now = utcnow()
    stale = db.scalars(
        select(Order)
        .where(
            Order.status == "pending",
            Order.accept_by.is_not(None),
            Order.accept_by < now,
        )
        .order_by(Order.placed_at.asc())
    ).all()

    cancelled: list[Order] = []
    for order in stale:
        reason = "Auto-cancelled: the restaurant didn't respond in time."
        admin = _first_admin(db)
        if admin is not None:
            cancel_order(db, order, admin, reason=reason)
        else:
            # No active admin account (bare fixtures): cancel directly but
            # keep the same customer-visible semantics.
            _silent_cancel(db, order, reason)
        notification_service.notify(db, order.user_id, f"Order #{order.id} cancelled", body=reason, order_id=order.id)
        audit.record(
            db,
            actor_user_id=None,
            action="order.auto_cancelled",
            resource_type="order",
            resource_id=order.id,
            detail="accept_by deadline passed",
        )
        cancelled.append(order)
    if cancelled:
        db.commit()
    return cancelled


def _silent_cancel(db, order: Order, reason: str) -> None:
    order.status = "cancelled"
    order.cancel_reason = reason[:120]
    if order.payment:
        order.payment.status = "cancelled"
    db.add(
        OrderStatusHistory(order_id=order.id, status="cancelled", note=reason)
    )


def alert_unclaimed_ready(db) -> list[Order]:
    """One deduped admin notification for pickup orders nobody claims."""
    timeout = _int_setting(db, "order_pickup_timeout_min", 30)
    cutoff = utcnow() - timedelta(minutes=timeout)
    stale = db.scalars(
        select(Order)
        .where(
            Order.status == "ready_for_pickup",
            ~Order.delivery.has(),
            Order.placed_at < cutoff,
        )
        .order_by(Order.placed_at.asc())
    ).all()

    alerted: list[Order] = []
    admin_ids = _admin_ids(db)
    for order in stale:
        title = f"Order #{order.id} still waiting for a rider"
        if notification_service.has_notification(db, order_id=order.id, title=title):
            continue  # already alerted once
        for admin_id in admin_ids:
            notification_service.notify(
                db,
                admin_id,
                title,
                body=(
                    f"{order.restaurant.name if order.restaurant else 'A kitchen'} "
                    f"has been ready since {order.placed_at:%H:%M} UTC."
                ),
                order_id=order.id,
                dedupe=False,
            )
        alerted.append(order)
    if alerted:
        db.commit()
    return alerted


def maintenance_step(db) -> dict:
    cancelled = cancel_stale_pending(db)
    alerted = alert_unclaimed_ready(db)
    return {
        "auto_cancelled": [o.id for o in cancelled],
        "rider_alerts": [o.id for o in alerted],
    }


def start_maintenance_loop(interval_seconds: int) -> None:
    """Background daemon loop — disabled when interval <= 0 (tests)."""
    if interval_seconds <= 0:
        return

    from ..db.session import SessionLocal

    def loop() -> None:
        while True:
            time.sleep(interval_seconds)
            try:
                with SessionLocal() as db:
                    result = maintenance_step(db)
                if result["auto_cancelled"] or result["rider_alerts"]:
                    logger.info("maintenance: %s", result)
            except Exception:  # never take the process down
                logger.exception("maintenance step failed")

    threading.Thread(target=loop, name="cabago-maintenance", daemon=True).start()


_SETTINGS = get_settings  # re-exported so main.py reads only this module
