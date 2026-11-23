"""Admin console endpoints."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.pagination import paginate, pagination_params
from ..db.models import MenuItem, PromoCode, Restaurant, Review, User
from ..db.session import get_db
from ..dependencies import require_roles
from ..schemas import (
    AssignRiderRequest,
    BarangaySaveRequest,
    BarangayToggleRequest,
    CategoryCreateRequest,
    CategoryUpdateRequest,
    OrderStatusRequest,
    PromoCreateRequest,
    RestaurantCreateRequest,
    RestaurantUpdateRequest,
    RoleChangeRequest,
    SettingsUpdateRequest,
    TownProfileUpdateRequest,
    UserStatusRequest,
    create_values,
    patch_values,
)
from ..serializers import (
    serialize_barangay,
    serialize_menu_item,
    serialize_order,
    serialize_promo,
    serialize_restaurant,
    serialize_review,
    serialize_user,
)
from ..services import admin_service
from ..services import town_profile

router = APIRouter(prefix="/admin", tags=["admin"])

admin_only = require_roles("admin")
pagination = Depends(pagination_params)


# ---- stats -----------------------------------------------------------

@router.get("/stats")
def stats(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    return admin_service.stats(db)


# ---- users -----------------------------------------------------------

@router.get("/users")
def list_users(
    request: Request,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    args = {key: value for key, value in request.query_params.items()}
    page, per_page = page_args
    # "Last active" comes from the security trail, not the users table.
    last_active = admin_service.last_active_map(db)

    def with_last_active(u) -> dict:
        from ..serializers import timestamp

        data = serialize_user(u)
        data["last_active_at"] = timestamp(last_active.get(u.id) or u.created_at)
        return data

    return paginate(
        db, admin_service.list_users_query(args), with_last_active, page, per_page
    )


@router.patch("/users/{user_id}/role")
def set_role(
    user_id: int,
    payload: RoleChangeRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    user = admin_service.set_role(db, admin, user_id, payload.role)
    return {"user": serialize_user(user)}


@router.patch("/users/{user_id}/status")
def set_user_status(
    user_id: int,
    payload: UserStatusRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    """Suspend or reactivate an account (the Users table's one button)."""
    user = admin_service.set_user_active(db, admin, user_id, payload.is_active)
    return {"user": serialize_user(user)}


@router.delete("/users/{user_id}")
def delete_user(
    user_id: int,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_user(db, admin, user_id)
    return {"success": True, "message": "User deleted."}


# ---- restaurants -----------------------------------------------------

@router.get("/restaurants")
def list_restaurants(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    page, per_page = page_args
    query = select(Restaurant).order_by(Restaurant.id)
    return paginate(db, query, serialize_restaurant, page, per_page)


@router.post("/restaurants", status_code=201)
def create_restaurant(
    payload: RestaurantCreateRequest,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    restaurant = admin_service.create_restaurant(db, create_values(payload))
    return {"restaurant": serialize_restaurant(restaurant)}


@router.patch("/restaurants/{restaurant_id}")
def update_restaurant(
    restaurant_id: int,
    payload: RestaurantUpdateRequest,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    restaurant = admin_service.update_restaurant(
        db, restaurant_id, patch_values(payload)
    )
    return {"restaurant": serialize_restaurant(restaurant)}


@router.delete("/restaurants/{restaurant_id}")
def delete_restaurant(
    restaurant_id: int,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_restaurant(db, admin, restaurant_id)
    return {"success": True, "message": "Restaurant deleted."}


# ---- menu items ------------------------------------------------------

@router.get("/menu-items")
def list_menu_items(
    restaurant_id: int | None = Query(default=None),
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    page, per_page = page_args
    query = select(MenuItem).order_by(MenuItem.id)
    if restaurant_id:
        query = query.where(MenuItem.restaurant_id == restaurant_id)
    return paginate(db, query, serialize_menu_item, page, per_page)


# ---- orders ----------------------------------------------------------

@router.get("/orders")
def list_orders(
    request: Request,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    args = {key: value for key, value in request.query_params.items()}
    page, per_page = page_args
    return paginate(
        db,
        admin_service.orders_query(args),
        lambda o: serialize_order(o, viewer=admin),
        page,
        per_page,
    )


@router.patch("/orders/{order_id}/status")
def update_order_status(
    order_id: int,
    payload: OrderStatusRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    order = admin_service.force_order_status(
        db, admin, order_id, payload.status, note=payload.note
    )
    return {"order": serialize_order(order, viewer=admin)}


@router.delete("/orders/{order_id}")
def delete_order(
    order_id: int,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_order(db, admin, order_id)
    return {"success": True, "message": f"Order #{order_id} deleted."}


@router.post("/orders/{order_id}/assign-rider")
def assign_rider(
    order_id: int,
    payload: AssignRiderRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    """Admin dispatch when no rider has claimed a ready order."""
    order = admin_service.assign_rider(db, admin, order_id, payload.rider_id)
    return {"order": serialize_order(order, viewer=admin)}


# ---- riders ----------------------------------------------------------

@router.get("/riders")
def riders_board(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    return {"items": admin_service.riders_tab(db)}


# ---- audit log ---------------------------------------------------------

@router.get("/audit-logs")
def audit_logs(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
    page_args: tuple[int, int] = Depends(pagination_params),
):
    page, per_page = page_args
    return paginate(db, admin_service.audit_logs_query(), _serialize_audit, page, per_page)


def _serialize_audit(entry) -> dict:
    from ..serializers import timestamp

    return {
        "id": entry.id,
        "actor_user_id": entry.actor_user_id,
        "action": entry.action,
        "resource_type": entry.resource_type,
        "resource_id": entry.resource_id,
        "detail": entry.detail,
        "created_at": timestamp(entry.created_at),
    }


# ---- promo codes -----------------------------------------------------

@router.get("/promos")
def list_promos(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    promos = db.scalars(select(PromoCode).order_by(PromoCode.code)).all()
    return {"items": [serialize_promo(promo) for promo in promos]}


@router.post("/promos", status_code=201)
def create_promo(
    payload: PromoCreateRequest,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    promo = admin_service.create_promo(db, create_values(payload))
    return {"promo": {"code": promo.code, "is_active": promo.is_active}}


@router.post("/promos/{code}/toggle")
def toggle_promo(
    code: str,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    promo = admin_service.toggle_promo(db, code)
    return {"promo": {"code": promo.code, "is_active": promo.is_active}}


@router.delete("/promos/{code}")
def delete_promo(
    code: str,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_promo(db, code)
    return {"success": True}


# ---- categories ------------------------------------------------------

@router.get("/categories")
def list_categories(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    return {
        "items": [
            {
                "id": category.id,
                "name": category.name,
                "icon": category.icon,
                "sort_order": category.sort_order,
                "is_active": category.is_active,
            }
            for category in admin_service.list_categories(db)
        ]
    }


@router.post("/categories", status_code=201)
def create_category(
    payload: CategoryCreateRequest,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    category = admin_service.create_category(db, create_values(payload))
    return {
        "category": {
            "id": category.id,
            "name": category.name,
            "icon": category.icon,
        }
    }


@router.patch("/categories/{category_id}")
def update_category(
    category_id: int,
    payload: CategoryUpdateRequest,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    category = admin_service.update_category(
        db, category_id, patch_values(payload)
    )
    return {
        "category": {
            "id": category.id,
            "name": category.name,
            "icon": category.icon,
        }
    }


@router.delete("/categories/{category_id}")
def delete_category(
    category_id: int,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_category(db, category_id)
    return {"success": True}


# ---- barangays + delivery settings -----------------------------------

@router.get("/barangays")
def list_barangays(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    return {
        "items": [
            {
                "id": barangay.id,
                "name": barangay.name,
                "delivery_fee": (
                    float(barangay.delivery_fee)
                    if barangay.delivery_fee is not None
                    else None
                ),
                "is_deliverable": barangay.is_deliverable,
            }
            for barangay in admin_service.list_barangays(db)
        ]
    }


@router.post("/barangays", status_code=201)
def save_barangay(
    payload: BarangaySaveRequest,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    barangay = admin_service.save_barangay(db, create_values(payload))
    return {"barangay": {"id": barangay.id, "name": barangay.name}}


@router.delete("/barangays/{barangay_id}")
def delete_barangay(
    barangay_id: int,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_barangay(db, barangay_id)
    return {"success": True}


@router.patch("/barangays/{barangay_id}/coverage")
def update_barangay_coverage(
    barangay_id: int,
    payload: BarangayToggleRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    """Toggle deliverable and/or override the per-barangay fee."""
    from ..services import audit

    values = patch_values(payload)
    if not values:
        from ..core.exceptions import ApiError

        raise ApiError(400, "Send is_deliverable and/or delivery_fee.")
    barangay, detail = town_profile.set_barangay_coverage(
        db, barangay_id, values
    )
    audit.record(
        db,
        actor_user_id=admin.id,
        action="barangay.coverage_updated",
        resource_type="barangay",
        resource_id=barangay.id,
        detail=detail,
    )
    db.commit()
    db.refresh(barangay)
    return {"barangay": serialize_barangay(barangay)}


# ---- town profile ------------------------------------------------------

@router.get("/town-profile")
def get_town_profile(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    return town_profile.get_town_profile(db)


@router.patch("/town-profile")
def update_town_profile(
    payload: TownProfileUpdateRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    """Replace the whole town profile atomically (town + delivery + hours)."""
    from ..services import audit

    profile, detail = town_profile.update_town_profile(
        db, create_values(payload)
    )
    audit.record(
        db,
        actor_user_id=admin.id,
        action="town_profile.updated",
        resource_type="app_settings",
        detail=detail,
    )
    db.commit()
    return {"profile": profile}


@router.get("/settings")
def get_settings(
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    return admin_service.get_delivery_settings(db)


@router.patch("/settings")
def update_settings(
    payload: SettingsUpdateRequest,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    from ..services import audit

    result = admin_service.update_delivery_settings(db, create_values(payload))
    audit.record(
        db,
        actor_user_id=admin.id,
        action="settings.updated",
        resource_type="app_settings",
        detail=f"mode={result['delivery_mode']} fee={result['service_fee']}",
    )
    db.commit()
    return result


# ---- reviews ---------------------------------------------------------

@router.get("/reviews")
def list_reviews(
    request: Request,
    _: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    args = {key: value for key, value in request.query_params.items()}
    reviews = db.scalars(admin_service.list_reviews_query(args)).all()
    return {
        "items": [
            {
                "id": review.id,
                "order_id": review.order_id,
                "restaurant_id": review.restaurant_id,
                "rating": review.rating,
                "comment": review.comment,
                "created_at": serialize_review(review)["created_at"],
            }
            for review in reviews
        ]
    }


@router.delete("/reviews/{review_id}")
def delete_review(
    review_id: int,
    admin: User = Depends(admin_only),
    db: Session = Depends(get_db),
):
    admin_service.delete_review(db, admin, review_id)
    return {"success": True}
