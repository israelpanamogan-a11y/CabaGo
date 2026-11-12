"""Addresses + delivery-fee rules (Cabadbaran City only)."""
from __future__ import annotations

from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.validators import validate_landmark
from ..db.models import Address, AppSetting, Barangay, Restaurant, User


def list_addresses(db: Session, user: User) -> list[Address]:
    return list(
        db.scalars(
            select(Address)
            .where(Address.user_id == user.id)
            .order_by(Address.is_default.desc(), Address.id)
        ).all()
    )


def cabadbaran_barangay(db: Session, barangay_name: str | None) -> Barangay:
    """Delivery-area gate: only seeded, deliverable Cabadbaran barangays."""
    name = (barangay_name or "").strip()
    if not name:
        raise ApiError(
            400,
            "Pick a barangay — we only deliver within Cabadbaran City.",
            errors={"barangay": ["required"]},
            code="OUTSIDE_DELIVERY_AREA",
        )
    row = db.scalar(select(Barangay).where(Barangay.name == name))
    if row is None:
        raise ApiError(
            400,
            f"'{name}' is outside our delivery area — we only deliver within "
            "Cabadbaran City.",
            errors={"barangay": ["outside Cabadbaran City"]},
            code="OUTSIDE_DELIVERY_AREA",
        )
    if not row.is_deliverable:
        raise ApiError(
            400,
            f"We don't deliver to {name} yet.",
            errors={"barangay": ["not deliverable yet"]},
            code="OUTSIDE_DELIVERY_AREA",
        )
    return row


def create_address(db: Session, user: User, data: dict) -> Address:
    values = dict(data)
    values["barangay"] = cabadbaran_barangay(db, values.get("barangay")).name
    values["city"] = "Cabadbaran City"
    # The IT 107 Delivery Landmark for this address.
    values["landmark"] = validate_landmark(values.get("landmark"))
    addr = Address(user_id=user.id, **values)
    if addr.is_default or not list_addresses(db, user):
        _set_default(db, addr, user)
    db.add(addr)
    db.commit()
    db.refresh(addr)
    return addr


def update_address(db: Session, user: User, address_id: int, data: dict) -> Address:
    addr = user_address_or_404(db, user, address_id)
    values = dict(data)
    if "barangay" in values:
        values["barangay"] = cabadbaran_barangay(db, values["barangay"]).name
    if "city" in values:
        values["city"] = "Cabadbaran City"
    if "landmark" in values:
        values["landmark"] = validate_landmark(values["landmark"])
    if values.get("street") is not None and not str(values["street"]).strip():
        raise ApiError(
            400, "Street address can't be empty.", errors={"street": ["required"]}
        )
    for key, value in values.items():
        setattr(addr, key, value)
    if values.get("is_default"):
        _set_default(db, addr, user)
    db.commit()
    db.refresh(addr)
    return addr


def delete_address(db: Session, user: User, address_id: int) -> None:
    addr = user_address_or_404(db, user, address_id)
    db.delete(addr)
    db.commit()


def set_default(db: Session, user: User, address_id: int) -> Address:
    addr = user_address_or_404(db, user, address_id)
    _set_default(db, addr, user)
    db.commit()
    db.refresh(addr)
    return addr


def user_address_or_404(db: Session, user: User, address_id: int) -> Address:
    addr = db.get(Address, address_id)
    if not addr or addr.user_id != user.id:
        raise ApiError(404, "Address not found.")
    return addr


def _set_default(db: Session, new_default: Address, user: User) -> None:
    current = list_addresses(db, user)
    for other in current:
        other.is_default = other.id == new_default.id
    new_default.is_default = True


# ---- delivery fee ---------------------------------------------------

def get_delivery_mode(db: Session) -> str:
    row = db.get(AppSetting, "delivery_mode")
    return row.value if row else "flat"


def compute_delivery_fee(
    db: Session, restaurant: Restaurant, barangay_name: str | None
) -> Decimal:
    """Platform mode 'per_barangay' wins; otherwise the restaurant's flat fee."""
    if barangay_name and get_delivery_mode(db) == "per_barangay":
        barangay = db.scalar(select(Barangay).where(Barangay.name == barangay_name))
        if barangay is None or not barangay.is_deliverable:
            raise ApiError(
                400,
                f"We don't deliver to {barangay_name or 'that area'} yet.",
                code="OUTSIDE_DELIVERY_AREA",
            )
        if barangay.delivery_fee is not None:
            return Decimal(barangay.delivery_fee)
    return Decimal(restaurant.delivery_fee or 0)
