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
    """Full registration (handout §4).

    Core fields (ID Number, split names, birthdate, six-part address,
    email, username, password) plus this system's own fields, the three
    authentication questions and the RA 10173 privacy consent.
    """

    # --- core ---
    # The schema only checks that a value was sent; every length and
    # format rule lives in `core/validators.py` so the error message is
    # the one the handout asks for (not Pydantic's generic one).
    id_number: str = Field(min_length=1, max_length=64)
    first_name: str = Field(min_length=1, max_length=64)
    middle_name: str | None = Field(default=None, max_length=64)
    last_name: str = Field(min_length=1, max_length=64)
    name_extension: str | None = Field(default=None, max_length=32)
    birthdate: str = Field(min_length=1, max_length=32)
    purok_street: str = Field(min_length=1, max_length=100)
    barangay: str = Field(min_length=1, max_length=100)
    city: str = Field(min_length=1, max_length=100)
    province: str = Field(min_length=1, max_length=100)
    country: str = Field(min_length=1, max_length=100)
    zip_code: str = Field(min_length=1, max_length=16)
    email: str = Field(min_length=1, max_length=120)
    username: str = Field(min_length=1, max_length=64)
    password: str = Field(min_length=1, max_length=128)
    confirm_password: str = Field(min_length=1, max_length=128)
    # --- this system's fields (handout §4.2) ---
    phone: str = Field(min_length=1, max_length=32)
    cuisine_preference: str | None = Field(default=None, max_length=40)
    allergies: str | None = Field(default=None, max_length=200)
    delivery_landmark: str | None = Field(default=None, max_length=200)
    # --- authentication questions (handout §5) ---
    answer_1: str = Field(min_length=1, max_length=100)
    answer_2: str = Field(min_length=1, max_length=100)
    answer_3: str = Field(min_length=1, max_length=100)
    # --- privacy consent (handout §4.3) ---
    privacy_consent: bool = False
    # --- bot trap (protection 8): hidden field, must stay empty ---
    website: str | None = Field(default=None, max_length=100)


class LoginRequest(APIModel):
    """Step 1 of the log-in: username, password and CAPTCHA (§8.1)."""

    username: str = Field(min_length=1, max_length=120)
    password: str = Field(min_length=1, max_length=64)
    #: The CAPTCHA answer - optional in the schema so the server can
    #: answer with its own "Captcha is required." message.
    captcha: str | None = Field(default=None, max_length=10)
    #: The id handed out with the CAPTCHA image (server keeps the answer).
    captcha_id: str | None = Field(default=None, max_length=64)


class OtpVerifyRequest(APIModel):
    """Step 2: the 6-digit code sent by email (§6)."""

    username: str = Field(min_length=1, max_length=120)
    code: str = Field(min_length=4, max_length=10)
    captcha: str | None = Field(default=None, max_length=10)
    captcha_id: str | None = Field(default=None, max_length=64)


class ResendOtpRequest(APIModel):
    username: str = Field(min_length=1, max_length=120)


class ForgotPasswordRequest(APIModel):
    """Identify the account and answer a security question (§10)."""

    username: str = Field(min_length=1, max_length=120)
    question_number: int = Field(ge=1, le=8)
    answer: str = Field(min_length=1, max_length=50)
    confirm_answer: str = Field(min_length=1, max_length=50)
    captcha: str | None = Field(default=None, max_length=10)
    captcha_id: str | None = Field(default=None, max_length=64)


class ChangePasswordRequest(APIModel):
    """Set the new password after a verified reset (§11)."""

    code: str = Field(min_length=4, max_length=10)
    password: str = Field(min_length=1, max_length=64)
    confirm_password: str = Field(min_length=1, max_length=64)
    captcha: str | None = Field(default=None, max_length=10)
    captcha_id: str | None = Field(default=None, max_length=64)


class CaptchaRequest(APIModel):
    """The CAPTCHA answer is checked with the id we handed out."""

    captcha_id: str = Field(min_length=1, max_length=64)
    answer: str = Field(min_length=1, max_length=10)


class ProfileUpdateRequest(APIModel):
    full_name: str | None = Field(default=None, max_length=120)
    phone: str | None = None
    email: EmailStr | None = None
    current_password: str | None = None
    new_password: str | None = Field(default=None, min_length=8, max_length=120)
    # --- IT 107 system fields -------------------------------------------
    # A customer's allergies change, so they must be able to correct them
    # after registration. Past orders keep the snapshot they were made
    # with.
    cuisine_preference: str | None = Field(default=None, max_length=40)
    allergies: str | None = Field(default=None, max_length=200)
    delivery_landmark: str | None = Field(default=None, max_length=200)


# ---------------------------------------------------------------------
# Addresses
# ---------------------------------------------------------------------

class AddressCreateRequest(APIModel):
    label: str = Field(default="Home", max_length=60)
    street: str = Field(min_length=1, max_length=255)
    apt: str | None = Field(default=None, max_length=120)
    barangay: str | None = Field(default=None, max_length=120)
    city: str = Field(default="Cabadbaran City", max_length=120)
    #: The IT 107 "Delivery Landmark" - "near 7-Eleven", "beside the church".
    #: Shown to the rider who delivers here.
    landmark: str | None = Field(default=None, max_length=100)
    is_default: bool = False


class AddressUpdateRequest(APIModel):
    label: str | None = Field(default=None, max_length=60)
    street: str | None = Field(default=None, max_length=255)
    apt: str | None = Field(default=None, max_length=120)
    barangay: str | None = Field(default=None, max_length=120)
    city: str | None = Field(default=None, max_length=120)
    landmark: str | None = Field(default=None, max_length=100)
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


class UserStatusRequest(APIModel):
    #: False suspends the account (login is refused), True reactivates it.
    is_active: bool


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


class BarangayToggleRequest(APIModel):
    is_deliverable: bool | None = None
    delivery_fee: Decimal | None = Field(default=None, ge=0)


_TIME_RE = r"^([01][0-9]|2[0-3]):[0-5][0-9]$"


class TownDayHours(APIModel):
    day: Literal[
        "Monday", "Tuesday", "Wednesday", "Thursday",
        "Friday", "Saturday", "Sunday",
    ]
    open: str = Field(pattern=_TIME_RE)
    close: str = Field(pattern=_TIME_RE)
    enabled: bool = True

    @model_validator(mode="after")
    def open_before_close(self):
        if self.enabled and self.open >= self.close:
            raise ValueError("open must be before close")
        return self


class TownDeliverySettings(APIModel):
    base_delivery_fee: Decimal = Field(ge=0, le=10000)
    minimum_order: Decimal = Field(ge=0, le=100000)
    included_km: int = Field(ge=0, le=100)
    fee_per_km: Decimal = Field(ge=0, le=10000)
    eta_min: int = Field(ge=1, le=300)
    eta_max: int = Field(ge=1, le=300)
    last_order_minutes: int = Field(ge=1, le=240)

    @model_validator(mode="after")
    def eta_order(self):
        if self.eta_min > self.eta_max:
            raise ValueError("eta_min must be <= eta_max")
        return self


class TownProfileUpdateRequest(APIModel):
    """Full town profile (the admin console saves everything atomically)."""

    name: str = Field(min_length=1, max_length=120)
    province: str = Field(min_length=1, max_length=60)
    country: str = Field(min_length=1, max_length=60)
    timezone: str = Field(min_length=1, max_length=60)
    accepting_orders: bool
    delivery: TownDeliverySettings
    hours: list[TownDayHours]

    @model_validator(mode="after")
    def exactly_one_day_each(self):
        days = [entry.day for entry in self.hours]
        if len(days) != 7 or len(set(days)) != 7:
            raise ValueError("hours must contain each day of the week once")
        return self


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
