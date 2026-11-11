"""Order endpoints: list, checkout, track, cancel, transitions, reviews."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Header, Query, Response
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.pagination import paginate, pagination_params
from ..db.models import Order, Review, User
from ..db.session import get_db
from ..dependencies import get_current_user, require_roles
from ..schemas import (
    CancelRequest,
    CheckoutRequest,
    OrderStatusRequest,
    ReviewRequest,
)
from ..serializers import serialize_order, serialize_review
from ..services import cart_service, order_service
from ..services.admin_service import recalculate_restaurant_rating

router = APIRouter(prefix="/orders", tags=["orders"])

customer = require_roles("customer")
pagination = Depends(pagination_params)


@router.get("")
def my_orders(
    status: str | None = Query(default=None),
    q: str | None = Query(default=None, description="Search by order id or restaurant name."),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    page, per_page = page_args
    query = order_service.list_orders_query(db, user, status, q)
    return paginate(db, query, serialize_order, page, per_page)


@router.post("", status_code=201)
def checkout(
    payload: CheckoutRequest,
    response: Response,
    idempotency_key: str | None = Header(default=None, alias="Idempotency-Key"),
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    """Create the order from the server-side cart.

    Send an ``Idempotency-Key`` header (or body field) and retries return the
    original order instead of creating a duplicate.
    """
    order, created = cart_service.checkout(
        db, user, payload.model_dump(), idempotency_key=idempotency_key
    )
    response.status_code = 201 if created else 200
    return {
        "order": serialize_order(order),
        "timeline": order_service.order_timeline(order),
        "replayed": not created,
    }


@router.get("/{order_id}")
def get_order(
    order_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    order = order_service.accessible_order(db, order_id, user)
    return {
        "order": serialize_order(order),
        "timeline": order_service.order_timeline(order),
    }


@router.get("/{order_id}/timeline")
def get_timeline(
    order_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    order = order_service.accessible_order(db, order_id, user)
    return {
        "status": order.status,
        "timeline": order_service.order_timeline(order),
    }


@router.post("/{order_id}/cancel")
def cancel_order(
    order_id: int,
    payload: CancelRequest | None = None,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Body is optional: ``{"reason": "..."}`` explains the cancellation to
    the other side (stored as cancel_reason, shown in the timeline)."""
    order = order_service.accessible_order(db, order_id, user)
    order = order_service.cancel_order(
        db, order, user, reason=payload.reason if payload else None
    )
    return {"order": serialize_order(order)}


@router.post("/{order_id}/reorder")
def reorder_order(
    order_id: int,
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    """One tap: rebuild the basket from a past order.

    Unavailable dishes are skipped and reported — the basket is never
    silently different.
    """
    order = order_service.accessible_order(db, order_id, user)
    if order.user_id != user.id:
        raise ApiError(404, "Order not found.")
    cart = cart_service.reorder(db, user, order)
    return cart


@router.patch("/{order_id}/status")
def update_status(
    order_id: int,
    payload: OrderStatusRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    order = order_service.accessible_order(db, order_id, user)
    rider_rider_id = (
        user.rider_profile.id
        if user.role_name == "rider" and user.rider_profile
        else None
    )
    order = order_service.transition_order(
        db,
        order,
        payload.status,
        user,
        note=payload.note,
        rider_rider_id=rider_rider_id,
    )
    return {
        "order": serialize_order(order),
        "timeline": order_service.order_timeline(order),
    }


@router.post("/{order_id}/review", status_code=201)
def review_order(
    order_id: int,
    payload: ReviewRequest,
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    """One review per delivered order; restaurant rating is recomputed."""
    order = order_service.accessible_order(db, order_id, user)
    if order.user_id != user.id:
        raise ApiError(403, "Only the customer can review their order.")
    if order.status != "delivered":
        raise ApiError(
            400,
            "You can review once your order is delivered.",
            code="ORDER_NOT_DELIVERED",
        )
    if order.review:
        raise ApiError(
            409, "You already reviewed this order.", code="REVIEW_EXISTS"
        )

    review = Review(
        order_id=order.id,
        user_id=user.id,
        restaurant_id=order.restaurant_id,
        rating=payload.rating,
        comment=payload.comment,
    )
    db.add(review)
    db.commit()
    db.refresh(review)
    recalculate_restaurant_rating(db, order.restaurant)
    return {"review": serialize_review(review)}
