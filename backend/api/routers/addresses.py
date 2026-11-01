"""Delivery address endpoints."""
from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ..db.models import User
from ..db.session import get_db
from ..dependencies import get_current_user
from ..schemas import (
    AddressCreateRequest,
    AddressUpdateRequest,
    create_values,
    patch_values,
)
from ..serializers import serialize_address
from ..services import address_service

router = APIRouter(prefix="/addresses", tags=["addresses"])


@router.get("")
def list_addresses(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return {
        "items": [
            serialize_address(address)
            for address in address_service.list_addresses(db, user)
        ]
    }


@router.post("", status_code=201)
def create_address(
    payload: AddressCreateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    address = address_service.create_address(db, user, create_values(payload))
    return {"address": serialize_address(address)}


@router.patch("/{address_id}")
def update_address(
    address_id: int,
    payload: AddressUpdateRequest,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    address = address_service.update_address(
        db, user, address_id, patch_values(payload)
    )
    return {"address": serialize_address(address)}


@router.patch("/{address_id}/default")
def default_address(
    address_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    address = address_service.set_default(db, user, address_id)
    return {"address": serialize_address(address)}


@router.delete("/{address_id}")
def delete_address(
    address_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    address_service.delete_address(db, user, address_id)
    return {"success": True}
