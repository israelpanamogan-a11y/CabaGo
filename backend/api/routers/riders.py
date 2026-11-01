"""Rider endpoints: profile, available pickups, deliveries, earnings."""
from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..db.models import User
from ..db.session import get_db
from ..dependencies import require_roles
from ..schemas import (
    ClaimDeliveryRequest,
    DeliveryStatusRequest,
    RemitCashRequest,
    RiderProfileUpdateRequest,
    patch_values,
)
from ..services import rider_service

router = APIRouter(prefix="/riders", tags=["riders"])

rider_only = require_roles("rider")


def _profile_view(profile) -> dict:
    return {
        "id": profile.id,
        "vehicle": profile.vehicle,
        "plate_number": profile.plate_number,
        "license_no": profile.license_no,
        "is_available": profile.is_available,
        "cash_remitted": float(profile.cash_remitted or 0),
    }


@router.get("/me")
def me(
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    profile = rider_service.rider_profile_or_404(user)
    return {"rider": _profile_view(profile), "stats": rider_service.rider_stats(db, user)}


@router.patch("/me")
def update_profile(
    payload: RiderProfileUpdateRequest,
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    profile = rider_service.rider_profile_or_404(user)
    for key, value in patch_values(payload).items():
        setattr(profile, key, value)
    db.commit()
    db.refresh(profile)
    return {"rider": _profile_view(profile)}


@router.get("/available")
def available(
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    profile = rider_service.rider_profile_or_404(user)
    return {"items": rider_service.available_orders(db, profile)}


@router.post("/claim")
def claim(
    payload: ClaimDeliveryRequest,
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    rider_service.claim_delivery(db, payload.order_id, user)
    return {"success": True, "message": "Delivery claimed."}


@router.get("/deliveries")
def my_deliveries(
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    return {"items": rider_service.claimed_deliveries(db, user)}


@router.patch("/deliveries/{delivery_id}")
def update_delivery(
    delivery_id: int,
    payload: DeliveryStatusRequest,
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    return {
        "order": rider_service.update_delivery(db, user, delivery_id, payload.status)
    }


@router.get("/history")
def history(
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    return {"items": rider_service.rider_history(db, user)}


@router.get("/stats")
def stats(
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    return {"stats": rider_service.rider_stats(db, user)}


@router.post("/me/remit")
def remit(
    payload: RemitCashRequest,
    user: User = Depends(rider_only),
    db: Session = Depends(get_db),
):
    """Turn collected COD cash over to the admin ticker."""
    rider_service.remit_cash(db, user, payload.amount)
    return {"success": True, "stats": rider_service.rider_stats(db, user)}
