"""Current-user profile + favorites."""
from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..db.models import Favorite, Restaurant, User
from ..db.session import get_db
from ..dependencies import get_current_user
from ..schemas import ProfileUpdateRequest, patch_values
from ..serializers import serialize_address, serialize_me, serialize_restaurant
from ..services import address_service, auth_service

router = APIRouter(prefix="/users", tags=["users"])


@router.get("/me")
def me(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    """Profile + saved addresses in one call (app bootstrap)."""
    return {
        "user": serialize_me(user),
        "addresses": [
            serialize_address(address)
            for address in address_service.list_addresses(db, user)
        ],
    }


@router.patch("/me")
def update_profile(
    payload: ProfileUpdateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    data = patch_values(payload)
    return {"user": auth_service.update_profile(db, user, data)}


@router.get("/me/favorites")
def my_favorites(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    favorites = db.scalars(
        select(Favorite).where(Favorite.user_id == user.id)
    ).all()
    ids = [favorite.restaurant_id for favorite in favorites]
    rows = (
        db.scalars(select(Restaurant).where(Restaurant.id.in_(ids))).all()
        if ids
        else []
    )
    by_id = {restaurant.id: restaurant for restaurant in rows}
    return {
        "items": [
            serialize_restaurant(by_id[favorite.restaurant_id])
            for favorite in favorites
            if favorite.restaurant_id in by_id
        ]
    }


@router.post("/me/favorites/{restaurant_id}")
def add_favorite(
    restaurant_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    if not db.get(Restaurant, restaurant_id):
        raise ApiError(404, "Restaurant not found.")
    if not db.get(Favorite, (user.id, restaurant_id)):
        db.add(Favorite(user_id=user.id, restaurant_id=restaurant_id))
        db.commit()
    return {"success": True}


@router.delete("/me/favorites/{restaurant_id}")
def remove_favorite(
    restaurant_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    favorite = db.get(Favorite, (user.id, restaurant_id))
    if favorite:
        db.delete(favorite)
        db.commit()
    return {"success": True}
