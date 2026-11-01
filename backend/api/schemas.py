"""Pydantic request models.

Only *requests* are modelled here. Responses keep the original dict
shapes (see `api/serializers.py`) because the Flutter client depends on them
exactly.
"""
from __future__ import annotations

from decimal import Decimal
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, model_validator

ORDER_STATUSES = (
    "pending",
    "accepted",
    "preparing",
    "ready_for_pickup",
    "out_for_delivery",
    "delivered",
    "cancelled",
)


class APIModel(BaseModel):
    model_config = ConfigDict(extra="ignore")


# ---------------------------------------------------------------------
# Auth / users
# ---------------------------------------------------------------------

class RegisterRequest(APIModel):
    full_name: str = Field(min_length=1, max_length=120)
    email: EmailStr
    phone: str | None = None
    address: str | None = None
    barangay: str | None = None
    password: str = Field(min_length=8, max_length=120)
    confirm_password: str


class LoginRequest(APIModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=120)


class ProfileUpdateRequest(APIModel):
    full_name: str | None = Field(default=None, max_length=120)
    phone: str | None = None
    email: EmailStr | None = None
    current_password: str | None = None
    new_password: str | None = Field(default=None, min_length=8, max_length=120)


# ---------------------------------------------------------------------
# Addresses
# ---------------------------------------------------------------------

class AddressCreateRequest(APIModel):
    label: str = Field(default="Home", max_length=60)
    street: str = Field(min_length=1, max_length=255)
    apt: str | None = Field(default=None, max_length=120)
    barangay: str | None = Field(default=None, max_length=120)
    city: str = Field(default="Cabadbaran City", max_length=120)
    is_default: bool = False


class AddressUpdateRequest(APIModel):
    label: str | None = Field(default=None, max_length=60)
    street: str | None = Field(default=None, max_length=255)
    apt: str | None = Field(default=None, max_length=120)
    barangay: str | None = Field(default=None, max_length=120)
    city: str | None = Field(default=None, max_length=120)
    is_default: bool | None = None


# ---------------------------------------------------------------------
# Restaurants / menu
# ---------------------------------------------------------------------

class RestaurantCreateRequest(APIModel):
    name: str = Field(min_length=1, max_length=120)
    category_id: int
    cuisine: str = ""
    tags: str | None = None
    description: str | None = None
    image_url: str | None = None
    badge: str | None = Field(default=None, max_length=60)
    price_range: str | None = Field(default=None, max_length=20)
    delivery_fee: Decimal = Field(default=Decimal("0"), ge=0)
    delivery_time_min: int = Field(default=20, ge=1, le=180)
    delivery_time_max: int = Field(default=40, ge=1, le=300)
    is_featured: bool = False
    is_active: bool = True
    is_open: bool = True
    opening_hours: str | None = None
    busy_extra_minutes: int | None = Field(default=None, ge=0, le=180)
    owner_user_id: int | None = None

    @model_validator(mode="after")
    def times_ordered(self):
        if self.delivery_time_min > self.delivery_time_max:
            raise ValueError("delivery_time_min must be <= delivery_time_max")
        return self


class RestaurantUpdateRequest(APIModel):
    name: str | None = Field(default=None, max_length=120)
    category_id: int | None = None
    cuisine: str | None = None
    tags: str | None = None
    description: str | None = None
    image_url: str | None = None
    badge: str | None = Field(default=None, max_length=60)
    price_range: str | None = Field(default=None, max_length=20)
    delivery_fee: Decimal | None = Field(default=None, ge=0)
    delivery_time_min: int | None = Field(default=None, ge=1, le=180)
    delivery_time_max: int | None = Field(default=None, ge=1, le=300)
    is_featured: bool | None = None
    is_active: bool | None = None
    is_open: bool | None = None
    opening_hours: str | None = None
    busy_extra_minutes: int | None = Field(default=None, ge=0, le=180)
    owner_user_id: int | None = None


class RestaurantProfileUpdateRequest(APIModel):
    name: str | None = Field(default=None, max_length=120)
    cuisine: str | None = None
    tags: str | None = None
    description: str | None = None
    image_url: str | None = None
    price_range: str | None = None
    delivery_fee: Decimal | None = Field(default=None, ge=0)
    delivery_time_min: int | None = Field(default=None, ge=1, le=180)
    delivery_time_max: int | None = Field(default=None, ge=1, le=300)
    is_open: bool | None = None
    opening_hours: str | None = None
    busy_extra_minutes: int | None = Field(default=None, ge=0, le=180)


class MenuItemCreateRequest(APIModel):
    restaurant_id: int
    name: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=200)
    price: Decimal = Field(ge=0)
    calories: int | None = Field(default=None, ge=0)
    image_url: str | None = None
    tag: str | None = Field(default=None, max_length=60)
    is_bestseller: bool = False
    is_available: bool = True


class MenuItemUpdateRequest(APIModel):
    restaurant_id: int | None = None
    name: str | None = Field(default=None, max_length=120)
    description: str | None = Field(default=None, max_length=200)
    price: Decimal | None = Field(default=None, ge=0)
    calories: int | None = Field(default=None, ge=0)
    image_url: str | None = None
    tag: str | None = Field(default=None, max_length=60)
    is_bestseller: bool | None = None
    is_available: bool | None = None


class AvailabilityRequest(APIModel):
    is_available: bool = True


# ---------------------------------------------------------------------
# Cart / checkout
# ---------------------------------------------------------------------

class CartAddRequest(APIModel):
    menu_item_id: int
    quantity: int = Field(ge=1, le=99)
    # Explicit consent to replace a basket from a different restaurant.
    # Without it the API answers 409 CART_RESTAURANT_CONFLICT.
    confirm_replace: bool = False


class CartUpdateRequest(APIModel):
    quantity: int = Field(ge=1, le=99)


class CartPromoRequest(APIModel):
    code: str | None = Field(default=None, max_length=40)


class CheckoutRequest(APIModel):
    address_id: int
    # Launch policy: cash on delivery only. Anything else is rejected with
    # PAYMENT_METHOD_UNAVAILABLE by the service (clear message, not a generic
    # validation error).
    payment_method: str = "cod"
    promo_code: str | None = Field(default=None, max_length=40)
    customer_note: str | None = Field(default=None, max_length=300)
    idempotency_key: str | None = Field(default=None, max_length=64)


# ---------------------------------------------------------------------
# Orders / rider
# ---------------------------------------------------------------------

class OrderStatusRequest(APIModel):
    status: Literal[
        "pending",
        "accepted",
        "preparing",
        "ready_for_pickup",
        "out_for_delivery",
        "delivered",
        "cancelled",
    ]
    note: str | None = Field(default=None, max_length=200)


class DeliveryStatusRequest(APIModel):
    status: Literal["assigned", "picked_up", "delivered"]


class ClaimDeliveryRequest(APIModel):
    order_id: int


class RiderProfileUpdateRequest(APIModel):
    vehicle: str | None = Field(default=None, max_length=60)
    plate_number: str | None = Field(default=None, max_length=20)
    license_no: str | None = Field(default=None, max_length=40)
    is_available: bool | None = None


class RemitCashRequest(APIModel):
    amount: Decimal = Field(gt=0, max_digits=8, decimal_places=2)


class CancelRequest(APIModel):
    """Optional reason on POST /orders/{id}/cancel — stored as
    cancel_reason and shown to the other side of the order."""
    reason: str | None = Field(default=None, max_length=120)


class AssignRiderRequest(APIModel):
    rider_id: int


class ReviewRequest(APIModel):
    rating: int = Field(ge=1, le=5)
    comment: str | None = Field(default=None, max_length=500)


# ---------------------------------------------------------------------
# Admin
# ---------------------------------------------------------------------

class RoleChangeRequest(APIModel):
    role: str = Field(min_length=1, max_length=20)


class PromoCreateRequest(APIModel):
    code: str = Field(min_length=1, max_length=40)
    discount_type: Literal["percent", "fixed"]
    discount_value: Decimal = Field(gt=0)
    min_order: Decimal = Field(default=Decimal("0"), ge=0)
    description: str | None = Field(default=None, max_length=200)
    is_active: bool = True
    # P2: lifetime caps ("valid until Oct 31", "first 100 uses only").
    expires_at: str | None = Field(default=None, max_length=40)
    max_uses: int | None = Field(default=None, ge=1)


class CategoryCreateRequest(APIModel):
    name: str = Field(min_length=1, max_length=40)
    icon: str = Field(default="\U0001f37d\ufe0f", max_length=8)
    sort_order: int = 0
    is_active: bool = True


class CategoryUpdateRequest(APIModel):
    name: str | None = Field(default=None, max_length=40)
    icon: str | None = Field(default=None, max_length=8)
    sort_order: int | None = None
    is_active: bool | None = None


class BarangaySaveRequest(APIModel):
    name: str = Field(min_length=1, max_length=120)
    delivery_fee: Decimal | None = Field(default=None, ge=0)
    is_deliverable: bool = True


class SettingsUpdateRequest(APIModel):
    delivery_mode: Literal["flat", "per_barangay"]
    service_fee: Decimal | None = Field(default=None, ge=0)
    # P2 ops keys (optional here; GET returns current values for all).
    rider_payout: Decimal | None = Field(default=None, ge=0)
    order_accept_timeout_min: int | None = Field(default=None, ge=1, le=180)
    order_pickup_timeout_min: int | None = Field(default=None, ge=1, le=480)


# ---------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------

def create_values(model: BaseModel) -> dict:
    """Full payload for INSERTs (defaults included)."""
    return model.model_dump()


def patch_values(model: BaseModel, *, drop_none: bool = True) -> dict:
    """Only the fields the client actually sent (PATCH semantics)."""
    data = model.model_dump(exclude_unset=True)
    if drop_none:
        data = {key: value for key, value in data.items() if value is not None}
    return data
