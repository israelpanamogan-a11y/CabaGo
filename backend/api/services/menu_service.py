"""Menu item management (restaurant owners + admins)."""
from __future__ import annotations

from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..db.models import MenuItem, Restaurant, User
from ..serializers import serialize_menu_item
from .catalog_service import can_manage, owner_restaurant_or_404


def get_item_or_404(db: Session, item_id: int) -> MenuItem:
    item = db.get(MenuItem, item_id)
    if not item:
        raise ApiError(404, "Menu item not found.")
    return item


def create_item(db: Session, user: User, data: dict) -> dict:
    restaurant = db.get(Restaurant, data.get("restaurant_id") or 0)
    if not restaurant:
        raise ApiError(
            400, "Pick a valid restaurant.", errors={"restaurant_id": ["unknown"]}
        )

    if user.role_name == "restaurant":
        own = owner_restaurant_or_404(db, user)
        if restaurant.id != own.id:
            raise ApiError(403, "You can only add dishes to your own restaurant.")

    values = dict(data)
    values["name"] = values["name"].strip()
    item = MenuItem(**values)
    db.add(item)
    db.commit()
    db.refresh(item)
    return serialize_menu_item(item)


def update_item(db: Session, user: User, item_id: int, data: dict) -> dict:
    item = get_item_or_404(db, item_id)
    if not can_manage(user, item.restaurant):
        raise ApiError(403, "You don't manage this restaurant.")

    for key, value in data.items():
        # A dish can never be moved to another restaurant through a PATCH.
        if key == "restaurant_id" and value != item.restaurant_id:
            continue
        setattr(item, key, value)
    db.commit()
    db.refresh(item)
    return serialize_menu_item(item)


def delete_item(db: Session, user: User, item_id: int) -> None:
    item = get_item_or_404(db, item_id)
    if not can_manage(user, item.restaurant):
        raise ApiError(403, "You don't manage this restaurant.")
    db.delete(item)
    db.commit()


def toggle_availability(db: Session, user: User, item_id: int, available: bool) -> dict:
    item = get_item_or_404(db, item_id)
    if not can_manage(user, item.restaurant):
        raise ApiError(403, "You don't manage this restaurant.")
    item.is_available = available
    db.commit()
    db.refresh(item)
    return serialize_menu_item(item)
