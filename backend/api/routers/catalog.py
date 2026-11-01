"""Public catalog: restaurants, menus, categories, barangays, uploads."""
from __future__ import annotations

from fastapi import APIRouter, Depends, File, Form, Query, Request, UploadFile
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.pagination import paginate, pagination_params
from ..db.models import Barangay, Category, Favorite, MenuItem, Restaurant, User
from ..db.session import get_db
from ..dependencies import get_current_user, get_optional_user, require_roles
from ..schemas import (
    AvailabilityRequest,
    MenuItemCreateRequest,
    MenuItemUpdateRequest,
    RestaurantUpdateRequest,
    create_values,
    patch_values,
)
from ..serializers import (
    serialize_barangay,
    serialize_menu_item,
    serialize_restaurant,
)
from ..services import catalog_service, menu_service
from ..services import admin_service, upload_service

router = APIRouter(tags=["catalog"])

OWNER_EDITABLE_FIELDS = {
    "name",
    "cuisine",
    "tags",
    "description",
    "image_url",
    "price_range",
    "delivery_fee",
    "delivery_time_min",
    "delivery_time_max",
    "is_open",
    "opening_hours",
    "busy_extra_minutes",
}


# ---- browsing --------------------------------------------------------

@router.get("/restaurants")
def list_restaurants(
    request: Request,
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    args = {key: value for key, value in request.query_params.items()}
    query = catalog_service.list_restaurants(args)
    page, per_page = page_args
    return paginate(db, query, serialize_restaurant, page, per_page)


@router.get("/restaurants/featured")
def featured(
    limit: int = Query(default=3),
    db: Session = Depends(get_db),
):
    items = catalog_service.featured_restaurants(db, limit)
    return {"items": [serialize_restaurant(restaurant) for restaurant in items]}


@router.get("/restaurants/categories")
def categories(db: Session = Depends(get_db)):
    rows = db.scalars(
        select(Category)
        .where(Category.is_active.is_(True))
        .order_by(Category.sort_order, Category.name)
    ).all()
    return {
        "items": [
            {"id": category.id, "name": category.name, "icon": category.icon}
            for category in rows
        ]
    }


@router.get("/restaurants/me")
def my_restaurant(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Restaurant portal home: profile + full menu (including unavailable)."""
    restaurant = catalog_service.owner_restaurant_or_404(db, user)
    view = serialize_restaurant(restaurant)
    view["menu_items"] = catalog_service.restaurant_menu(
        db, restaurant, include_unavailable=True
    )
    return {"restaurant": view}


@router.get("/restaurants/{restaurant_id}")
def get_restaurant(restaurant_id: int, db: Session = Depends(get_db)):
    restaurant = catalog_service.restaurant_or_404(db, restaurant_id)
    return {"restaurant": serialize_restaurant(restaurant)}


@router.get("/restaurants/{restaurant_id}/menu-items")
def get_menu(
    restaurant_id: int,
    user: User | None = Depends(get_optional_user),
    db: Session = Depends(get_db),
):
    """Public menu; owners/admins also see unavailable dishes."""
    restaurant = catalog_service.restaurant_or_404(db, restaurant_id)
    include_unavailable = bool(user and catalog_service.can_manage(user, restaurant))
    return {
        "items": catalog_service.restaurant_menu(
            db, restaurant, include_unavailable=include_unavailable
        )
    }


@router.patch("/restaurants/{restaurant_id}")
def update_restaurant(
    restaurant_id: int,
    payload: RestaurantUpdateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Owners send whitelisted profile fields; admins may send everything."""
    if user.role_name == "admin":
        restaurant = admin_service.update_restaurant(
            db, restaurant_id, patch_values(payload)
        )
    elif user.role_name == "restaurant":
        target = db.get(Restaurant, restaurant_id)
        if not target or target.owner_user_id != user.id:
            raise ApiError(403, "You don't manage this restaurant.")
        data = {
            key: value
            for key, value in patch_values(payload).items()
            if key in OWNER_EDITABLE_FIELDS
        }
        restaurant = catalog_service.update_own_profile(db, user, data)
    else:
        raise ApiError(403, "You don't have permission to do that.")
    return {"restaurant": serialize_restaurant(restaurant)}


# ---- owner dashboard -------------------------------------------------

@router.get("/restaurants/me/stats")
def my_restaurant_stats(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Owner dashboard numbers: order mix, revenue, menu health."""
    restaurant = catalog_service.owner_restaurant_or_404(db, user)
    return catalog_service.owner_stats(db, restaurant)


@router.get("/restaurants/me/reviews")
def my_restaurant_reviews(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    """Reviews of the owner's restaurant (newest first, paged)."""
    restaurant = catalog_service.owner_restaurant_or_404(db, user)
    page, per_page = page_args
    from ..core.pagination import paginate
    from ..serializers import serialize_order_review

    return paginate(
        db,
        catalog_service.owner_reviews_query(restaurant),
        serialize_order_review,
        page,
        per_page,
    )


@router.post("/restaurants/{restaurant_id}/favorite")
def toggle_favorite(
    restaurant_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not db.get(Restaurant, restaurant_id):
        raise ApiError(404, "Restaurant not found.")
    favorite = db.get(Favorite, (user.id, restaurant_id))
    if favorite:
        db.delete(favorite)
        saved = False
    else:
        db.add(Favorite(user_id=user.id, restaurant_id=restaurant_id))
        saved = True
    db.commit()
    return {"saved": saved}


# ---- menu items ------------------------------------------------------

@router.get("/menu-items/{item_id}")
def get_menu_item(item_id: int, db: Session = Depends(get_db)):
    return {"menu_item": serialize_menu_item(menu_service.get_item_or_404(db, item_id))}


@router.post("/menu-items", status_code=201)
def create_menu_item(
    payload: MenuItemCreateRequest,
    user: User = Depends(require_roles("restaurant", "admin")),
    db: Session = Depends(get_db),
):
    return {
        "menu_item": menu_service.create_item(db, user, create_values(payload))
    }


@router.patch("/menu-items/{item_id}")
def update_menu_item(
    item_id: int,
    payload: MenuItemUpdateRequest,
    user: User = Depends(require_roles("restaurant", "admin")),
    db: Session = Depends(get_db),
):
    return {
        "menu_item": menu_service.update_item(
            db, user, item_id, patch_values(payload)
        )
    }


@router.delete("/menu-items/{item_id}")
def delete_menu_item(
    item_id: int,
    user: User = Depends(require_roles("restaurant", "admin")),
    db: Session = Depends(get_db),
):
    menu_service.delete_item(db, user, item_id)
    return {"success": True, "message": "Dish removed from the menu."}


@router.patch("/menu-items/{item_id}/availability")
def set_availability(
    item_id: int,
    payload: AvailabilityRequest,
    user: User = Depends(require_roles("restaurant", "admin")),
    db: Session = Depends(get_db),
):
    return {
        "menu_item": menu_service.toggle_availability(
            db, user, item_id, payload.is_available
        )
    }


# ---- uploads + delivery area ----------------------------------------

@router.post("/uploads", status_code=201)
async def upload_image(
    file: UploadFile = File(...),
    folder: str = Form("misc"),
    _: User = Depends(get_current_user),
):
    return await upload_service.save_upload(file, folder)


@router.get("/barangays")
def barangays(db: Session = Depends(get_db)):
    rows = db.scalars(select(Barangay).order_by(Barangay.name)).all()
    return {"items": [serialize_barangay(row) for row in rows]}
