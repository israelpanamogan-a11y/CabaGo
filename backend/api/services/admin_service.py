"""Admin console service: stats, users, catalog, orders, settings, reviews."""
from __future__ import annotations

from datetime import datetime
from decimal import Decimal

from sqlalchemy import func, or_, select
from sqlalchemy.orm import Session, selectinload

from ..core.exceptions import ApiError
from ..db.models import (
    ActivityLog,
    AppSetting,
    AuditLog,
    Barangay,
    Category,
    Delivery,
    MenuItem,
    Order,
    PromoCode,
    Restaurant,
    Review,
    Role,
    Rider,
    User,
)
from . import audit
from .order_service import transition_order

OPEN_STATUSES = ("pending", "accepted", "preparing", "ready_for_pickup", "out_for_delivery")


# ---- stats -----------------------------------------------------------

def stats(db: Session) -> dict:
    def one(query) -> int:
        return db.scalar(query) or 0

    delivered_revenue = db.scalar(
        select(func.coalesce(func.sum(Order.total), 0)).where(Order.status == "delivered")
    )
    status_counts = dict(
        db.execute(select(Order.status, func.count(Order.id)).group_by(Order.status)).all()
    )
    return {
        "users": one(select(func.count(User.id))),
        "admins": one(
            select(func.count(User.id)).join(Role).where(Role.name == "admin")
        ),
        "restaurants": one(select(func.count(Restaurant.id))),
        "dishes": one(select(func.count(MenuItem.id))),
        "orders": one(select(func.count(Order.id))),
        "open_orders": one(
            select(func.count(Order.id)).where(Order.status.in_(OPEN_STATUSES))
        ),
        "revenue": round(float(delivered_revenue or 0), 2),
        "riders": one(
            select(func.count(User.id)).join(Role).where(Role.name == "rider")
        ),
        "riders_online": one(
            select(func.count(Rider.id)).where(Rider.is_available.is_(True))
        ),
        "orders_needing_rider": one(
            select(func.count(Order.id)).where(
                Order.status == "ready_for_pickup", ~Order.delivery.has()
            )
        ),
        "orders_by_status": {
            status: int(status_counts.get(status, 0))
            for status in (
                "pending", "accepted", "preparing", "ready_for_pickup",
                "out_for_delivery", "delivered", "cancelled",
            )
        },
    }


# ---- users -----------------------------------------------------------

def list_users_query(args: dict):
    query = select(User)
    term = (args.get("q") or "").strip()
    if term:
        like = f"%{term}%"
        query = query.where(or_(User.full_name.ilike(like), User.email.ilike(like)))
    if role := args.get("role"):
        query = query.join(Role).where(Role.name == role)
    return query.order_by(User.id)


def last_active_map(db: Session) -> dict[int, datetime]:
    """user id -> most recent security event (handout §13 audit trail).

    The users table has no ``last_login`` column, so the console reads the
    activity log instead - one grouped query for the whole table. Accounts
    that never signed in fall back to their creation time.
    """
    rows = db.execute(
        select(ActivityLog.user_id, func.max(ActivityLog.created_at))
        .where(ActivityLog.user_id.is_not(None))
        .group_by(ActivityLog.user_id)
    ).all()
    return {uid: seen for uid, seen in rows if uid is not None}


def set_user_active(
    db: Session, admin_user: User, user_id: int, is_active: bool
) -> User:
    """Suspend (is_active=False) or reactivate an account.

    Suspension is what the login flow checks (auth_service rejects an
    inactive user), so this is the real "Suspend" the console's button
    claims to do - and it is audited like every other admin action.
    """
    if user_id == admin_user.id:
        raise ApiError(400, "You can't suspend your own account.")
    user = db.get(User, user_id)
    if not user:
        raise ApiError(404, "User not found.")
    user.is_active = is_active
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="user.reactivated" if is_active else "user.suspended",
        resource_type="user",
        resource_id=user.id,
        detail=f"{user.full_name} <{user.email}>",
    )
    db.commit()
    db.refresh(user)
    return user


def set_role(db: Session, admin_user: User, user_id: int, role_name: str) -> User:
    if user_id == admin_user.id:
        raise ApiError(400, "You can't change your own role.")
    user = db.get(User, user_id)
    if not user:
        raise ApiError(404, "User not found.")
    role = db.scalar(select(Role).where(Role.name == role_name))
    if not role:
        raise ApiError(
            400, "Unknown role.", errors={"role": ["unknown role"]}, code="VALIDATION"
        )
    previous = user.role_name
    user.role_id = role.id
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="user.role_changed",
        resource_type="user",
        resource_id=user.id,
        detail=f"{previous} -> {role.name}",
    )
    db.commit()
    db.refresh(user)
    return user


def delete_user(db: Session, admin_user: User, user_id: int) -> None:
    if user_id == admin_user.id:
        raise ApiError(400, "You can't delete your own account while signed in.")
    user = db.get(User, user_id)
    if not user:
        raise ApiError(404, "User not found.")
    if user.restaurants:
        raise ApiError(400, "Unlink this owner from their restaurant first.")
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="user.deleted",
        resource_type="user",
        resource_id=user.id,
        detail=user.email,
    )
    db.delete(user)
    db.commit()


# ---- restaurants / menu ----------------------------------------------

def create_restaurant(db: Session, data: dict) -> Restaurant:
    category = db.get(Category, data.get("category_id") or 0)
    if not category:
        raise ApiError(
            400, "Pick a valid category.", errors={"category_id": ["unknown"]}
        )
    owner_id = data.get("owner_user_id")
    if owner_id is not None and not db.get(User, owner_id):
        raise ApiError(
            400, "Pick a valid owner.", errors={"owner_user_id": ["unknown"]}
        )
    restaurant = Restaurant(**data)
    db.add(restaurant)
    db.commit()
    db.refresh(restaurant)
    return restaurant


def update_restaurant(db: Session, restaurant_id: int, data: dict) -> Restaurant:
    restaurant = db.get(Restaurant, restaurant_id)
    if not restaurant:
        raise ApiError(404, "Restaurant not found.")
    if "category_id" in data and not db.get(Category, data["category_id"]):
        raise ApiError(
            400, "Pick a valid category.", errors={"category_id": ["unknown"]}
        )
    if "owner_user_id" in data and data["owner_user_id"] is not None:
        if not db.get(User, data["owner_user_id"]):
            raise ApiError(
                400, "Pick a valid owner.", errors={"owner_user_id": ["unknown"]}
            )
    for key, value in data.items():
        setattr(restaurant, key, value)
    db.commit()
    db.refresh(restaurant)
    return restaurant


def delete_restaurant(db: Session, admin_user: User, restaurant_id: int) -> None:
    restaurant = db.get(Restaurant, restaurant_id)
    if not restaurant:
        raise ApiError(404, "Restaurant not found.")
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="restaurant.deleted",
        resource_type="restaurant",
        resource_id=restaurant.id,
        detail=restaurant.name,
    )
    db.delete(restaurant)
    db.commit()


# ---- orders ----------------------------------------------------------

def orders_query(args: dict):
    query = select(Order)
    if status := args.get("status"):
        query = query.where(Order.status == status)
    if restaurant_id := args.get("restaurant_id"):
        query = query.where(Order.restaurant_id == restaurant_id)
    term = (args.get("q") or "").strip()
    if term:
        like = f"%{term}%"
        query = query.join(User, Order.user_id == User.id).where(
            or_(User.full_name.ilike(like), Order.customer_note.ilike(like))
        )
    return query.options(
        selectinload(Order.customer),
        selectinload(Order.restaurant),
    ).order_by(Order.placed_at.desc(), Order.id.desc())

def delete_order(db: Session, admin_user: User, order_id: int) -> None:
    order = db.get(Order, order_id)
    if not order:
        raise ApiError(404, "Order not found.")
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="order.deleted",
        resource_type="order",
        resource_id=order.id,
        detail=f"status={order.status} total={order.total}",
    )
    db.delete(order)
    db.commit()


def force_order_status(
    db: Session, admin_user: User, order_id: int, status: str, note: str | None = None
) -> Order:
    order = db.get(Order, order_id)
    if not order:
        raise ApiError(404, "Order not found.")
    updated = transition_order(db, order, status, admin_user, note=note)
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="order.status_overridden",
        resource_type="order",
        resource_id=order.id,
        detail=f"-> {status}",
    )
    db.commit()
    return updated


def assign_rider(db: Session, admin_user: User, order_id: int, rider_id: int) -> Order:
    """Admin dispatch: put a specific rider on a ready-for-pickup order."""
    order = db.get(Order, order_id)
    if not order:
        raise ApiError(404, "Order not found.")
    if order.delivery:
        raise ApiError(
            409, "A rider is already assigned to this order.",
            errors={"order_id": ["already assigned"]},
            code="RIDER_ASSIGNED",
        )
    if order.status != "ready_for_pickup":
        raise ApiError(
            400,
            "Riders can only be assigned to orders waiting for pickup.",
            code="INVALID_TRANSITION",
        )
    rider = db.get(Rider, rider_id)
    if not rider:
        raise ApiError(
            400, "Pick a valid rider.", errors={"rider_id": ["unknown"]}
        )

    from . import notification_service

    db.add(Delivery(order_id=order.id, rider_id=rider.id, status="assigned"))
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise ApiError(
            409, "A rider is already assigned to this order.", code="RIDER_ASSIGNED"
        )
    notification_service.notify(
        db,
        rider.user_id,
        f"Admin assigned you order #{order.id}",
        body="Pick it up from the restaurant.",
        order_id=order.id,
        dedupe=False,
    )
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="order.rider_assigned",
        resource_type="order",
        resource_id=order.id,
        detail=f"rider_id={rider.id}",
    )
    db.commit()
    db.refresh(order)
    return order


def riders_tab(db: Session) -> list[dict]:
    """Riders board: profile, availability, claim state, COD remittance."""
    rows = db.execute(
        select(Rider, User).join(User, Rider.user_id == User.id).order_by(User.full_name)
    ).all()
    out = []
    for rider, user in rows:
        out.append(
            {
                "rider_id": rider.id,
                "user_id": user.id,
                "full_name": user.full_name,
                "email": user.email,
                "vehicle": rider.vehicle,
                "plate_number": rider.plate_number,
                "is_available": rider.is_available,
                "cash_remitted": float(rider.cash_remitted or 0),
                "active_deliveries": db.scalar(
                    select(func.count(Delivery.id)).where(
                        Delivery.rider_id == rider.id,
                        Delivery.status.in_(("assigned", "picked_up")),
                    )
                ) or 0,
                "total_delivered": db.scalar(
                    select(func.count(Delivery.id)).where(
                        Delivery.rider_id == rider.id,
                        Delivery.status == "delivered",
                    )
                ) or 0,
            }
        )
    return out


def audit_logs_query():
    return select(AuditLog).order_by(AuditLog.created_at.desc(), AuditLog.id.desc())


# ---- promo codes -----------------------------------------------------

def _parse_expires(value):
    if not value:
        return None
    try:
        return datetime.fromisoformat(str(value).replace("Z", "+00:00")).replace(
            tzinfo=None
        )
    except ValueError:
        raise ApiError(
            400,
            "expires_at must be an ISO date like 2026-12-31T23:59:59.",
            errors={"expires_at": ["invalid datetime"]},
        )


def create_promo(db: Session, data: dict) -> PromoCode:
    code = data["code"].strip().upper()
    if db.get(PromoCode, code):
        raise ApiError(409, f"Promo code {code} already exists.")
    promo = PromoCode(
        code=code,
        discount_type=data["discount_type"],
        discount_value=Decimal(data["discount_value"]),
        min_order=Decimal(data.get("min_order") or 0),
        description=data.get("description"),
        is_active=data.get("is_active", True),
        expires_at=_parse_expires(data.get("expires_at")),
        max_uses=data.get("max_uses"),
    )
    db.add(promo)
    db.commit()
    db.refresh(promo)
    return promo


def toggle_promo(db: Session, code: str) -> PromoCode:
    promo = db.get(PromoCode, code.upper())
    if not promo:
        raise ApiError(404, "Promo code not found.")
    promo.is_active = not promo.is_active
    db.commit()
    db.refresh(promo)
    return promo


def delete_promo(db: Session, code: str) -> None:
    promo = db.get(PromoCode, code.upper())
    if not promo:
        raise ApiError(404, "Promo code not found.")
    db.delete(promo)
    db.commit()


# ---- categories ------------------------------------------------------

def list_categories(db: Session) -> list[Category]:
    return list(
        db.scalars(
            select(Category).order_by(Category.sort_order, Category.name)
        ).all()
    )


def create_category(db: Session, data: dict) -> Category:
    name = (data.get("name") or "").strip().lower()
    if db.scalar(select(Category).where(Category.name == name)):
        raise ApiError(409, "That category already exists.")
    category = Category(
        name=name,
        icon=data.get("icon") or "🍽️",
        sort_order=data.get("sort_order", 0),
        is_active=data.get("is_active", True),
    )
    db.add(category)
    db.commit()
    db.refresh(category)
    return category


def update_category(db: Session, category_id: int, data: dict) -> Category:
    category = db.get(Category, category_id)
    if not category:
        raise ApiError(404, "Category not found.")
    if "name" in data:
        data["name"] = (data["name"] or "").strip().lower()
    for key, value in data.items():
        setattr(category, key, value)
    db.commit()
    db.refresh(category)
    return category


def delete_category(db: Session, category_id: int) -> None:
    category = db.get(Category, category_id)
    if not category:
        raise ApiError(404, "Category not found.")
    if category.restaurants:
        raise ApiError(400, "Move its restaurants to another category first.")
    db.delete(category)
    db.commit()


# ---- barangays + delivery settings -----------------------------------

def list_barangays(db: Session) -> list[Barangay]:
    return list(db.scalars(select(Barangay).order_by(Barangay.name)).all())


def save_barangay(db: Session, payload: dict) -> Barangay:
    name = (payload.get("name") or "").strip()
    if not name:
        raise ApiError(400, "Barangay name is required.")
    barangay = db.scalar(select(Barangay).where(Barangay.name == name))
    delivery_fee = payload.get("delivery_fee")
    if delivery_fee is not None:
        delivery_fee = Decimal(delivery_fee)
    if barangay:
        barangay.delivery_fee = delivery_fee
        barangay.is_deliverable = bool(payload.get("is_deliverable", True))
    else:
        barangay = Barangay(
            name=name,
            delivery_fee=delivery_fee,
            is_deliverable=bool(payload.get("is_deliverable", True)),
        )
        db.add(barangay)
    db.commit()
    db.refresh(barangay)
    return barangay


def delete_barangay(db: Session, barangay_id: int) -> None:
    barangay = db.get(Barangay, barangay_id)
    if not barangay:
        raise ApiError(404, "Barangay not found.")
    db.delete(barangay)
    db.commit()


SETTING_KEYS = (
    "delivery_mode",
    "service_fee",
    "rider_payout",
    "order_accept_timeout_min",
    "order_pickup_timeout_min",
)

NUMERIC_KEYS = {
    "service_fee",
    "rider_payout",
    "order_accept_timeout_min",
    "order_pickup_timeout_min",
}

DEFAULTS = {
    "delivery_mode": "flat",
    "service_fee": "45.00",
    "rider_payout": "30.00",
    "order_accept_timeout_min": "15",
    "order_pickup_timeout_min": "30",
}


def get_delivery_settings(db: Session) -> dict:
    rows = {
        row.key: row.value
        for row in db.scalars(
            select(AppSetting).where(AppSetting.key.in_(SETTING_KEYS))
        ).all()
    }
    def num(key: str) -> float:
        try:
            return float(rows.get(key) or DEFAULTS[key])
        except (TypeError, ValueError):
            return float(DEFAULTS[key])
    return {
        "delivery_mode": rows.get("delivery_mode") or "flat",
        "service_fee": num("service_fee"),
        "rider_payout": num("rider_payout"),
        "order_accept_timeout_min": int(num("order_accept_timeout_min")),
        "order_pickup_timeout_min": int(num("order_pickup_timeout_min")),
    }


def update_delivery_settings(db: Session, data: dict) -> dict:
    updates = {"delivery_mode": data["delivery_mode"]}
    for key in ("service_fee", "rider_payout",
                "order_accept_timeout_min", "order_pickup_timeout_min"):
        if data.get(key) is not None:
            try:
                value = float(data[key])
            except (TypeError, ValueError):
                raise ApiError(
                    400, f"{key} must be a number.",
                    errors={key: ["invalid number"]},
                )
            minima = {
                "service_fee": 0, "rider_payout": 0,
                "order_accept_timeout_min": 1, "order_pickup_timeout_min": 1,
            }
            if value < minima[key]:
                raise ApiError(
                    400,
                    f"{key} must be at least {minima[key]}.",
                    errors={key: [f"min {minima[key]}"]},
                )
            updates[key] = f"{value:g}" if key != "service_fee" else f"{value:.2f}"

    for key, value in updates.items():
        row = db.get(AppSetting, key)
        if row:
            row.value = value
        else:
            db.add(AppSetting(key=key, value=value))
    db.commit()
    return get_delivery_settings(db)


# ---- reviews ---------------------------------------------------------

def list_reviews_query(args: dict):
    query = select(Review)
    if restaurant_id := args.get("restaurant_id"):
        query = query.where(Review.restaurant_id == restaurant_id)
    return query.order_by(Review.created_at.desc())


def recalculate_restaurant_rating(db: Session, restaurant: Restaurant) -> None:
    avg, count = db.execute(
        select(func.avg(Review.rating), func.count(Review.id)).where(
            Review.restaurant_id == restaurant.id
        )
    ).one()
    restaurant.rating = round(float(avg or 0), 2)
    restaurant.rating_count = int(count or 0)
    db.commit()


def delete_review(db: Session, admin_user: User, review_id: int) -> None:
    review = db.get(Review, review_id)
    if not review:
        raise ApiError(404, "Review not found.")
    restaurant = review.restaurant
    audit.record(
        db,
        actor_user_id=admin_user.id,
        action="review.deleted",
        resource_type="review",
        resource_id=review.id,
        detail=f"order={review.order_id} rating={review.rating}",
    )
    db.delete(review)
    db.flush()
    recalculate_restaurant_rating(db, restaurant)
