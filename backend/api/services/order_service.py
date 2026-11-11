"""Order lifecycle: transitions, timelines, ownership, cancellation."""
from __future__ import annotations

from sqlalchemy import String, cast, or_, select
from sqlalchemy.orm import Session, selectinload

from ..core.exceptions import ApiError
from ..db.base import utcnow
from ..db.models import Order, OrderStatusHistory, Restaurant, User
from ..serializers import serialize_status_history
from . import notification_service

# Allowed forward transitions (from -> set of possible next states)
TRANSITIONS: dict[str, set[str]] = {
    "pending": {"accepted", "cancelled"},
    "accepted": {"preparing", "cancelled"},
    "preparing": {"ready_for_pickup", "cancelled"},
    "ready_for_pickup": {"out_for_delivery", "cancelled"},
    "out_for_delivery": {"delivered"},
    "delivered": set(),
    "cancelled": set(),
}

# Who may perform each transition (source status -> next status -> roles)
TRANSITION_ACTORS: dict[str, dict[str, set[str]]] = {
    "pending": {
        "accepted": {"restaurant", "admin"},
        "cancelled": {"customer", "restaurant", "admin"},
    },
    "accepted": {
        "preparing": {"restaurant", "admin"},
        "cancelled": {"customer", "restaurant", "admin"},
    },
    "preparing": {
        "ready_for_pickup": {"restaurant", "admin"},
        "cancelled": {"restaurant", "admin"},
    },
    "ready_for_pickup": {
        "out_for_delivery": {"rider", "admin"},
        "cancelled": {"admin"},
    },
    "out_for_delivery": {"delivered": {"rider", "admin"}},
}

DEFAULT_NOTES = {
    "accepted": "Order confirmed by the restaurant.",
    "preparing": "Your food is being prepared.",
    "ready_for_pickup": "Ready! Waiting for a rider to pick it up.",
    "out_for_delivery": "Your rider is on the way with your order.",
    "delivered": "Delivered. Enjoy your meal!",
    "cancelled": "Cancelled.",
}


def is_valid_status(status: str) -> bool:
    return status in TRANSITIONS


def transition_order(
    db: Session,
    order: Order,
    new_status: str,
    actor: User,
    *,
    note: str | None = None,
    rider_rider_id: int | None = None,
    reason: str | None = None,
) -> Order:
    """Validate + apply one status transition (400 for nonsense, 403 for
    someone else's order).

    ``reason`` (or ``note``) on a cancellation is stored as the order's
    ``cancel_reason`` so the timeline and the inbox both show *why*.
    """
    if not is_valid_status(new_status):
        raise ApiError(400, "Unknown order status.", code="VALIDATION")
    if new_status == order.status:
        raise ApiError(
            400,
            f"Order is already {order.status.replace('_', ' ')}.",
            code="INVALID_TRANSITION",
        )
    if new_status not in TRANSITIONS.get(order.status, set()):
        raise ApiError(
            400,
            f"Can't move an order from {order.status} to {new_status}.",
            code="INVALID_TRANSITION",
        )

    actor_role = actor.role_name
    allowed_actors = TRANSITION_ACTORS.get(order.status, {}).get(new_status, set())

    if actor_role == "restaurant":
        if not (order.restaurant and order.restaurant.owner_user_id == actor.id):
            raise ApiError(403, "This order belongs to another restaurant.")
        if actor_role not in allowed_actors:
            raise ApiError(403, "You don't have permission to move this order.")
    elif actor_role == "rider":
        if not (order.delivery and order.delivery.rider_id == rider_rider_id):
            raise ApiError(403, "Claim the delivery before updating it.")
        if actor_role not in allowed_actors:
            raise ApiError(403, "You don't have permission to move this order.")
    elif actor_role != "admin" and actor_role not in allowed_actors:
        raise ApiError(403, "You don't have permission to move this order.")

    order.status = new_status
    if new_status == "delivered":
        order.delivered_at = utcnow()
        # COD settles when the rider collects from the customer.
        if order.payment and order.payment.method == "cod":
            order.payment.status = "paid"
    elif new_status == "cancelled":
        order.cancel_reason = (
            reason or note or DEFAULT_NOTES["cancelled"]
        )[:120]
        if order.payment:
            order.payment.status = "cancelled"

    # One inbox row per order event, addressed to the customer. The actor
    # (owner/rider/admin) knows what they just did — they don't need a copy.
    notification_service.notify(
        db,
        order.user_id,
        f"Order #{order.id} {new_status.replace('_', ' ')}",
        body=order.cancel_reason if new_status == "cancelled" else (
            note or DEFAULT_NOTES.get(new_status)
        ),
        order_id=order.id,
    )

    db.add(
        OrderStatusHistory(
            order_id=order.id,
            status=new_status,
            note=note or DEFAULT_NOTES.get(new_status),
        )
    )
    db.commit()
    db.refresh(order)
    return order


def cancel_order(
    db: Session, order: Order, actor: User, reason: str | None = None
) -> Order:
    """Role-aware cancellation. Customers: pending/accepted. Restaurant:
    up to preparing. Admin: anything not on the road. ``reason`` becomes the
    order's ``cancel_reason`` and shows in the timeline + inbox."""
    if order.status in ("out_for_delivery", "delivered", "cancelled"):
        raise ApiError(
            400,
            "An order on the way or delivered can't be cancelled.",
            code="INVALID_TRANSITION",
        )

    role = actor.role_name
    if role == "customer":
        if order.user_id != actor.id:
            raise ApiError(404, "Order not found.")
        if order.status not in ("pending", "accepted"):
            raise ApiError(
                403,
                "The kitchen already started preparing this order. "
                "Ask the restaurant to cancel it.",
                code="CANNOT_CANCEL",
            )
    elif role == "restaurant":
        if not (order.restaurant and order.restaurant.owner_user_id == actor.id):
            raise ApiError(404, "Order not found.")
        if order.status not in ("pending", "accepted", "preparing"):
            raise ApiError(
                403,
                "This order is already waiting for a rider.",
                code="CANNOT_CANCEL",
            )
    elif role != "admin":
        raise ApiError(403, "You don't have permission to cancel this order.")

    order.status = "cancelled"
    order.cancel_reason = (
        reason
        or (
            "Cancelled by customer." if role == "customer"
            else "Cancelled by the restaurant." if role == "restaurant"
            else "Cancelled by admin."
        )
    )[:120]
    if order.payment:
        order.payment.status = "cancelled"
    cancel_note = order.cancel_reason
    notification_service.notify(
        db,
        order.user_id,
        f"Order #{order.id} cancelled",
        body=cancel_note,
        order_id=order.id,
    )
    db.add(
        OrderStatusHistory(
            order_id=order.id,
            status="cancelled",
            note=cancel_note,
        )
    )
    db.commit()
    db.refresh(order)
    return order


def order_timeline(order: Order) -> list[dict]:
    history = sorted(order.history, key=lambda h: (h.created_at, h.id))
    return [serialize_status_history(h) for h in history]


def accessible_order(db: Session, order_id: int, user: User) -> Order:
    """Customers see theirs; restaurant owners their store's; riders their
    claimed deliveries; admins everything."""
    order = db.get(Order, order_id)
    if not order:
        raise ApiError(404, "Order not found.")
    role = user.role_name
    ok = (
        role == "admin"
        or (role == "customer" and order.user_id == user.id)
        or (
            role == "restaurant"
            and order.restaurant
            and order.restaurant.owner_user_id == user.id
        )
        or (
            role == "rider"
            and order.delivery
            and user.rider_profile
            and order.delivery.rider_id == user.rider_profile.id
        )
    )
    if not ok:
        raise ApiError(404, "Order not found.")  # deliberately 404, not 403
    return order


def list_orders_query(
    db: Session, user: User, status: str | None = None, q: str | None = None
):
    """Role-scoped order list (no cross-role leaks).

    ``q`` searches the order reference and the restaurant name, so the
    customer can find "my orders" by either.
    """
    query = select(Order)

    if user.role_name == "admin":
        pass
    elif user.role_name == "customer":
        query = query.where(Order.user_id == user.id)
    elif user.role_name == "restaurant":
        own_ids = db.scalars(
            select(Restaurant.id).where(Restaurant.owner_user_id == user.id)
        ).all()
        query = query.where(Order.restaurant_id.in_(list(own_ids) or [0]))
    elif user.role_name == "rider":
        rider_id = user.rider_profile.id if user.rider_profile else 0
        query = query.where(Order.delivery.has(rider_id=rider_id))
    else:
        query = query.where(False)

    if status:
        query = query.where(Order.status == status)

    if q and q.strip():
        needle = f"%{q.strip()}%"
        query = query.outerjoin(Restaurant, Restaurant.id == Order.restaurant_id).where(
            or_(
                Order.id == int(q) if q.strip().isdigit() else False,
                Restaurant.name.ilike(needle),
                cast(Order.id, String).ilike(needle),
            )
        )

    return query.options(
        selectinload(Order.restaurant),
        selectinload(Order.address),
        selectinload(Order.order_items),
        selectinload(Order.payment),
        selectinload(Order.delivery),
    ).order_by(Order.placed_at.desc(), Order.id.desc())
