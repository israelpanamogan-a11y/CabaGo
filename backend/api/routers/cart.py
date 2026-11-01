"""Customer cart endpoints (server-side basket)."""
from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..db.models import User
from ..db.session import get_db
from ..dependencies import require_roles
from ..schemas import CartAddRequest, CartPromoRequest, CartUpdateRequest
from ..services import cart_service

router = APIRouter(prefix="/cart", tags=["cart"])

customer = require_roles("customer")


@router.get("")
def get_cart(
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    cart = cart_service.get_or_create_cart(db, user)
    return {"cart": cart_service.load_cart_json(db, cart, user)}


@router.post("/items", status_code=201)
def add_item(
    payload: CartAddRequest,
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    cart = cart_service.add_item(
        db,
        user,
        payload.menu_item_id,
        payload.quantity,
        confirm_replace=payload.confirm_replace,
    )
    return {"cart": cart}


@router.patch("/items/{cart_item_id}")
def update_item(
    cart_item_id: int,
    payload: CartUpdateRequest,
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    return {
        "cart": cart_service.update_item(db, user, cart_item_id, payload.quantity)
    }


@router.delete("/items/{cart_item_id}")
def remove_item(
    cart_item_id: int,
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    return {"cart": cart_service.remove_item(db, user, cart_item_id)}


@router.delete("")
def clear_cart(
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    cart_service.clear_cart(db, user)
    return {"success": True, "message": "Basket cleared."}


@router.post("/promo")
def apply_promo(
    payload: CartPromoRequest | None = None,
    user: User = Depends(customer),
    db: Session = Depends(get_db),
):
    code = (payload.code or "").strip().upper() if payload and payload.code else None
    return cart_service.apply_promo(db, user, code)
