"""Restaurant browsing + owner storefront management."""
from __future__ import annotations

from datetime import timedelta

from sqlalchemy import or_, select
from sqlalchemy.orm import Session, selectinload

from ..core.exceptions import ApiError
from ..db.models import Category, MenuItem, Restaurant, User
from ..serializers import serialize_menu_item


def list_restaurants(args: dict):
    """Returns a SELECT for the paginator. Filters: q, category, cuisine,
    featured, open."""
    query = select(Restaurant).where(Restaurant.is_active.is_(True))

    term = (args.get("q") or "").strip()
    if term:
        like = f"%{term}%"
        query = query.where(
            or_(
                Restaurant.name.ilike(like),
                Restaurant.cuisine.ilike(like),
                Restaurant.tags.ilike(like),
            )
        )

    # The IT 107 "Cuisine Preference" - the customer said they like
    # Filipino, so the feed can lead with Filipino kitchens. The tags
    # carry the cuisine too ("Filipino - BBQ - Silog Plates"), so a
    # preference never comes up empty just because the kitchen files it
    # under a different label.
    cuisine = (args.get("cuisine") or "").strip()
    if cuisine:
        query = query.where(
            or_(
                Restaurant.cuisine.ilike(cuisine),
                Restaurant.tags.ilike(f"%{cuisine}%"),
            )
        )

    category = args.get("category")
    if category:
        query = query.join(Category).where(
            or_(Category.name == category, Restaurant.category_id == _as_int(category))
        )

    if (args.get("featured") or "").lower() in ("1", "true"):
        query = query.where(Restaurant.is_featured.is_(True))
    if (args.get("open") or "").lower() in ("1", "true"):
        query = query.where(Restaurant.is_open.is_(True))

    sort = args.get("sort", "rating")
    if sort == "name":
        query = query.order_by(Restaurant.name)
    elif sort == "delivery":
        query = query.order_by(Restaurant.delivery_fee)
    else:
        query = query.order_by(Restaurant.rating.desc(), Restaurant.rating_count.desc())
    return query.options(selectinload(Restaurant.category))


def featured_restaurants(db: Session, limit: int = 3) -> list[Restaurant]:
    limit = max(1, min(limit, 12))
    return list(
        db.scalars(
            select(Restaurant)
            .where(Restaurant.is_active.is_(True), Restaurant.is_featured.is_(True))
            .order_by(Restaurant.rating.desc())
            .limit(limit)
            .options(selectinload(Restaurant.category))
        ).all()
    )


def restaurant_or_404(db: Session, restaurant_id: int) -> Restaurant:
    restaurant = db.get(Restaurant, restaurant_id)
    if not restaurant or not restaurant.is_active:
        raise ApiError(404, "Restaurant not found.")
    return restaurant


def restaurant_menu(
    db: Session, restaurant: Restaurant, include_unavailable: bool = False
) -> list[dict]:
    query = select(MenuItem).where(MenuItem.restaurant_id == restaurant.id)
    if not include_unavailable:
        query = query.where(MenuItem.is_available.is_(True))
    items = db.scalars(
        query.order_by(MenuItem.is_bestseller.desc(), MenuItem.id)
    ).all()
    return [serialize_menu_item(item) for item in items]


def owner_restaurant_or_404(db: Session, user: User) -> Restaurant:
    restaurant = db.scalar(
        select(Restaurant).where(Restaurant.owner_user_id == user.id)
    )
    if not restaurant:
        raise ApiError(404, "No restaurant is linked to your account yet.")
    return restaurant


def can_manage(user: User, restaurant: Restaurant) -> bool:
    return user.role_name == "admin" or (
        user.role_name == "restaurant" and restaurant.owner_user_id == user.id
    )


def update_own_profile(db: Session, user: User, data: dict) -> Restaurant:
    restaurant = owner_restaurant_or_404(db, user)
    for key, value in data.items():
        setattr(restaurant, key, value)
    db.commit()
    db.refresh(restaurant)
    return restaurant


def owner_stats(db: Session, restaurant: Restaurant) -> dict:
    """Order mix + revenue for the owner dashboard tiles."""
    from sqlalchemy import func

    from ..db.base import utcnow
    from ..db.models import Order

    today_start = utcnow().replace(hour=0, minute=0, second=0, microsecond=0)

    counts = dict(
        db.execute(
            select(Order.status, func.count(Order.id))
            .where(Order.restaurant_id == restaurant.id)
            .group_by(Order.status)
        ).all()
    )
    def n(status: str) -> int:
        return int(counts.get(status, 0))

    revenue = db.scalar(
        select(func.coalesce(func.sum(Order.total), 0)).where(
            Order.restaurant_id == restaurant.id,
            Order.status == "delivered",
        )
    )
    today_orders = db.scalar(
        select(func.count(Order.id)).where(
            Order.restaurant_id == restaurant.id,
            Order.placed_at >= today_start,
        )
    ) or 0
    menu_rows = db.execute(
        select(MenuItem.is_available, func.count(MenuItem.id))
        .where(MenuItem.restaurant_id == restaurant.id)
        .group_by(MenuItem.is_available)
    ).all()
    menu_counts = {available: int(c) for available, c in menu_rows}
    # Dishes without a photo sell less — the overview counts them.
    missing_photos = db.scalar(
        select(func.count(MenuItem.id)).where(
            MenuItem.restaurant_id == restaurant.id,
            or_(MenuItem.image_url.is_(None), MenuItem.image_url == ""),
        )
    ) or 0
    # Mon..Sun of the current week, for the "Orders this week" chart.
    week_start = today_start - timedelta(days=utcnow().weekday())
    week = [0] * 7
    placed_times = db.scalars(
        select(Order.placed_at).where(
            Order.restaurant_id == restaurant.id,
            Order.placed_at >= week_start,
        )
    )
    for placed_at in placed_times:
        if placed_at is None:
            continue
        index = (placed_at - week_start).days
        if 0 <= index < 7:
            week[index] += 1
    return {
        "restaurant_id": restaurant.id,
        "orders": sum(n(s) for s in counts),
        "pending": n("pending"),
        "accepted": n("accepted"),
        "preparing": n("preparing"),
        "ready_for_pickup": n("ready_for_pickup"),
        "out_for_delivery": n("out_for_delivery"),
        "delivered": n("delivered"),
        "cancelled": n("cancelled"),
        "revenue": round(float(revenue or 0), 2),
        "today_orders": int(today_orders),
        "open_orders": sum(
            n(s) for s in counts if s not in ("delivered", "cancelled")
        ),
        "week": week,
        "menu_items": menu_counts.get(True, 0) + menu_counts.get(False, 0),
        "unavailable_items": menu_counts.get(False, 0),
        "missing_photos": int(missing_photos),
        "rating": float(restaurant.rating or 0),
        "rating_count": restaurant.rating_count,
        "busy_extra_minutes": restaurant.busy_extra_minutes or 0,
        "needs_accept": n("pending") + n("accepted"),
    }


def owner_reviews_query(restaurant: Restaurant):
    from ..db.models import Review

    return (
        select(Review)
        .where(Review.restaurant_id == restaurant.id)
        .order_by(Review.created_at.desc(), Review.id.desc())
    )


def _as_int(value) -> int:
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0
