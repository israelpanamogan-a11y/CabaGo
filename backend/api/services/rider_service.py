"""Rider deliveries: claim, status updates, earnings."""
from __future__ import annotations

from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..db.base import utcnow
from ..db.models import Delivery, Order, OrderStatusHistory, User
from ..serializers import serialize_order, timestamp
from . import notification_service
from .cart_service import get_setting
from .order_service import transition_order


def rider_profile_or_404(user: User):
    profile = user.rider_profile
    if not profile:
        raise ApiError(404, "No rider profile on this account.", code="NO_RIDER")
    return profile


RIDER_PAYOUT_DEFAULT = "30.00"


def rider_payout(db: Session) -> Decimal:
    """Per-delivery payout override from app_settings (admin editable)."""
    try:
        return Decimal(get_setting(db, "rider_payout", RIDER_PAYOUT_DEFAULT))
    except (TypeError, ValueError):
        return Decimal(RIDER_PAYOUT_DEFAULT)


def available_orders(db: Session, profile=None) -> list[dict]:
    """Ready for pickup with no rider assigned.

    Offline riders see an empty board; the claim endpoint also rejects them
    so an offline rider can never take a delivery by racing an old screen.
    """
    if profile is not None and not profile.is_available:
        return []
    orders = db.scalars(
        select(Order)
        .where(Order.status == "ready_for_pickup", ~Order.delivery.has())
        .order_by(Order.placed_at.asc())
    ).all()
    return [serialize_order(order) for order in orders]


def claim_delivery(db: Session, order_id: int, user: User) -> dict:
    profile = rider_profile_or_404(user)
    if not profile.is_available:
        raise ApiError(
            403,
            "You're offline. Go online to claim deliveries.",
            code="RIDER_OFFLINE",
        )
    order = db.get(Order, order_id)
    if not order:
        raise ApiError(404, "Order not found.")
    if order.delivery:
        raise ApiError(409, "Another rider already claimed this delivery.")
    if order.status != "ready_for_pickup":
        raise ApiError(400, "That order isn't ready for pickup yet.")

    db.add(Delivery(order_id=order.id, rider_id=profile.id, status="assigned"))
    try:
        db.commit()
    except IntegrityError:
        # Unique order_id: first rider wins, second gets a clean 409.
        db.rollback()
        raise ApiError(409, "Another rider already claimed this delivery.")
    # Customer sees their rider's name shortly after the claim.
    notification_service.notify(
        db,
        order.user_id,
        f"Order #{order.id} picked up by a rider",
        body=f"{user.full_name} is handling your delivery.",
        order_id=order.id,
    )
    db.refresh(order)
    return serialize_order(order, viewer=user)


def claimed_deliveries(db: Session, user: User) -> list[dict]:
    profile = rider_profile_or_404(user)
    deliveries = db.scalars(
        select(Delivery)
        .where(Delivery.rider_id == profile.id, Delivery.status != "delivered")
        .order_by(Delivery.created_at.desc())
    ).all()
    out = []
    for delivery in deliveries:
        order = db.get(Order, delivery.order_id)
        if not order:
            continue
        view = serialize_order(order, viewer=user)
        view["delivery_status"] = delivery.status
        view["delivery_id"] = delivery.id
        out.append(view)
    return out


def update_delivery(db: Session, user: User, delivery_id: int, new_status: str) -> dict:
    """assigned -> picked_up -> delivered; mirrors the order forward."""
    profile = rider_profile_or_404(user)
    delivery = db.get(Delivery, delivery_id)
    if not delivery or delivery.rider_id != profile.id:
        raise ApiError(404, "Delivery not found.")
    if delivery.status == "delivered":
        raise ApiError(400, "This delivery is already completed.")

    order = db.get(Order, delivery.order_id)
    if not order:
        raise ApiError(404, "Order not found.")

    if new_status == "picked_up":
        if delivery.status != "assigned":
            raise ApiError(400, "This delivery is already picked up.")
        delivery.status = "picked_up"
        delivery.picked_up_at = utcnow()
        if order.status == "ready_for_pickup":
            order.status = "out_for_delivery"
            db.add(
                OrderStatusHistory(
                    order_id=order.id,
                    status="out_for_delivery",
                    note="Your rider is on the way with your order.",
                )
            )
        db.commit()
    elif new_status == "delivered":
        if delivery.status != "picked_up":
            raise ApiError(400, "Pick up the order first.")
        delivery.status = "delivered"
        delivery.delivered_at = utcnow()
        transition_order(
            db, order, "delivered", user, rider_rider_id=profile.id
        )
    else:
        raise ApiError(400, "Unsupported delivery status.")

    db.refresh(order)
    return serialize_order(order, viewer=user)


def rider_history(db: Session, user: User) -> list[dict]:
    profile = rider_profile_or_404(user)
    deliveries = db.scalars(
        select(Delivery)
        .where(Delivery.rider_id == profile.id, Delivery.status == "delivered")
        .order_by(Delivery.delivered_at.desc())
    ).all()
    out = []
    for delivery in deliveries:
        order = db.get(Order, delivery.order_id)
        if not order:
            continue
        out.append(
            {
                "order_id": order.id,
                "restaurant_name": order.restaurant.name if order.restaurant else None,
                "total": float(order.total),
                "delivered_at": timestamp(delivery.delivered_at),
            }
        )
    return out


def rider_stats(db: Session, user: User) -> dict:
    profile = rider_profile_or_404(user)
    delivered = db.scalars(
        select(Delivery).where(
            Delivery.rider_id == profile.id, Delivery.status == "delivered"
        )
    ).all()
    flat_fee_per_delivery = rider_payout(db)
    gross = 0.0
    cash_collected = Decimal("0.00")
    for delivery in delivered:
        order = db.get(Order, delivery.order_id)
        if order:
            gross += float(order.total)
            if order.payment and order.payment.method == "cod":
                cash_collected += Decimal(str(order.total))
    remitted = Decimal(str(profile.cash_remitted or 0))
    return {
        "total_deliveries": len(delivered),
        "earnings": round(len(delivered) * float(flat_fee_per_delivery), 2),
        "earnings_model": f"flat ₱{flat_fee_per_delivery:.2f}/delivery",
        "gross_value_delivered": round(gross, 2),
        "cash_collected": float(P2(cash_collected)),
        "cash_remitted": float(P2(remitted)),
        "cash_to_remit": float(P2(max(Decimal("0.00"), cash_collected - remitted))),
    }


def P2(value) -> Decimal:
    return Decimal(str(value)).quantize(Decimal("0.01"))


def remit_cash(db: Session, user: User, amount: Decimal) -> None:
    """Rider turns over collected cash to the admin ticker."""
    profile = rider_profile_or_404(user)
    amount = Decimal(str(amount)).quantize(Decimal("0.01"))
    if amount <= 0:
        raise ApiError(
            400, "Remittance amount must be positive.", code="VALIDATION"
        )
    delivered = db.scalars(
        select(Delivery).where(
            Delivery.rider_id == profile.id, Delivery.status == "delivered"
        )
    ).all()
    collected = Decimal("0.00")
    for delivery in delivered:
        order = db.get(Order, delivery.order_id)
        if order and order.payment and order.payment.method == "cod":
            collected += Decimal(str(order.total))
    if Decimal(str(profile.cash_remitted or 0)) + amount > collected + Decimal("0.01"):
        raise ApiError(
            400,
            "You can't remit more cash than you have collected.",
            code="REMIT_TOO_MUCH",
        )
    profile.cash_remitted = P2(Decimal(str(profile.cash_remitted or 0)) + amount)
    db.commit()
    db.refresh(profile)
