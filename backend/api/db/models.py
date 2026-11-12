"""SQLAlchemy models for the existing CabaGo PostgreSQL schema.

Mirrors `db/schema.sql` + the original models, plus three additive
migration columns used by the FastAPI implementation:

* orders.idempotency_key       - duplicate-submission protection
* order_items.name_snapshot    - historical item name snapshot
* audit_logs                   - sensitive action trail
* P2 additions                 - cancel_reason/accept_by, opening hours,
  promo usage limits, rider cash remittance, notifications
"""
from __future__ import annotations

from datetime import datetime
from decimal import Decimal

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    Numeric,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
    text,
)
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .base import Base, utcnow


class Role(Base):
    __tablename__ = "roles"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(String(20), nullable=False, unique=True)

    users: Mapped[list["User"]] = relationship(back_populates="role")


class User(Base):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    full_name: Mapped[str] = mapped_column(String(120), nullable=False)
    email: Mapped[str] = mapped_column(String(255), nullable=False, unique=True)
    #: Masked display hint only (e.g. "+63•••••1234"). The real contact
    #: number lives in ``phone_ciphertext`` (AES-256, protection 13).
    phone: Mapped[str | None] = mapped_column(String(20))
    phone_ciphertext: Mapped[str | None] = mapped_column(Text)
    phone_index: Mapped[str | None] = mapped_column(String(64), index=True)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    role_id: Mapped[int] = mapped_column(ForeignKey("roles.id"), nullable=False, index=True)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    # --- IT 107 registration fields (handout §4) ----------------------
    #: Primary key of the registration form: xxxx-xxxx (handout §4.4).
    id_number: Mapped[str | None] = mapped_column(String(20), unique=True, index=True)
    #: Login name, 6-20 characters (seeded), unique.
    username: Mapped[str | None] = mapped_column(String(32), unique=True, index=True)
    first_name: Mapped[str | None] = mapped_column(String(24))
    middle_name: Mapped[str | None] = mapped_column(String(24))
    last_name: Mapped[str | None] = mapped_column(String(24))
    name_extension: Mapped[str | None] = mapped_column(String(8))
    birthdate: Mapped[datetime | None] = mapped_column()
    #: Always recalculated server-side from ``birthdate`` (handout §4.6).
    age: Mapped[int | None] = mapped_column(SmallInteger)
    # --- address, six fields (handout §4.7) --------------------------
    purok_street: Mapped[str | None] = mapped_column(String(50))
    address_barangay: Mapped[str | None] = mapped_column(String(50))
    address_city: Mapped[str | None] = mapped_column(String(50))
    address_province: Mapped[str | None] = mapped_column(String(50))
    address_country: Mapped[str | None] = mapped_column(String(50))
    zip_code: Mapped[str | None] = mapped_column(String(4))
    # --- system fields for this system (handout §4.2) ----------------
    cuisine_preference: Mapped[str | None] = mapped_column(String(30))
    allergies: Mapped[str | None] = mapped_column(String(100))
    delivery_landmark: Mapped[str | None] = mapped_column(String(100))
    #: Date/time the RA 10173 privacy consent was ticked (handout §4.3).
    privacy_consent_at: Mapped[datetime | None] = mapped_column()
    #: Set once the registration OTP has been accepted (handout §6.1).
    email_verified_at: Mapped[datetime | None] = mapped_column()

    role: Mapped[Role] = relationship(back_populates="users")
    addresses: Mapped[list["Address"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )
    rider_profile: Mapped["Rider | None"] = relationship(
        back_populates="user", uselist=False, cascade="all, delete-orphan"
    )
    restaurants: Mapped[list["Restaurant"]] = relationship(back_populates="owner")
    orders: Mapped[list["Order"]] = relationship(
        back_populates="customer", cascade="all, delete-orphan"
    )
    reviews: Mapped[list["Review"]] = relationship(
        back_populates="user", cascade="all, delete-orphan"
    )

    @property
    def role_name(self) -> str | None:
        return self.role.name if self.role else None

    def has_role(self, name: str) -> bool:
        return self.role_name == name


class Address(Base):
    __tablename__ = "addresses"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    label: Mapped[str] = mapped_column(String(60), nullable=False, default="Home")
    street: Mapped[str] = mapped_column(String(255), nullable=False)
    apt: Mapped[str | None] = mapped_column(String(120))
    barangay: Mapped[str | None] = mapped_column(String(120))
    city: Mapped[str] = mapped_column(String(120), nullable=False, default="Cabadbaran City")
    #: The IT 107 "Delivery Landmark" for this address ("near 7-Eleven").
    #: Shown to the rider who is assigned to deliver here.
    landmark: Mapped[str | None] = mapped_column(String(100))
    is_default: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    user: Mapped[User] = relationship(back_populates="addresses")


class AppSetting(Base):
    __tablename__ = "app_settings"

    key: Mapped[str] = mapped_column(String(60), primary_key=True)
    value: Mapped[str] = mapped_column(String(255), nullable=False)


class Rider(Base):
    __tablename__ = "riders"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id"), nullable=False, unique=True
    )
    vehicle: Mapped[str | None] = mapped_column(String(60), default="Motorcycle")
    plate_number: Mapped[str | None] = mapped_column(String(20))
    license_no: Mapped[str | None] = mapped_column(String(40))
    is_available: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    cash_remitted: Mapped[Decimal] = mapped_column(
        Numeric(8, 2), nullable=False, default=0, server_default=text("0")
    )
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    user: Mapped[User] = relationship(back_populates="rider_profile")
    deliveries: Mapped[list["Delivery"]] = relationship(back_populates="rider")


class Category(Base):
    __tablename__ = "categories"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(String(40), nullable=False, unique=True)
    icon: Mapped[str | None] = mapped_column(String(8), default="🍽️")
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    sort_order: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    restaurants: Mapped[list["Restaurant"]] = relationship(back_populates="category")


class Restaurant(Base):
    __tablename__ = "restaurants"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    owner_user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    category_id: Mapped[int] = mapped_column(
        ForeignKey("categories.id"), nullable=False, index=True
    )
    cuisine: Mapped[str] = mapped_column(String(120), nullable=False, default="")
    tags: Mapped[str | None] = mapped_column(String(160))
    description: Mapped[str | None] = mapped_column(Text)
    image_url: Mapped[str | None] = mapped_column(Text)
    badge: Mapped[str | None] = mapped_column(String(60))
    rating: Mapped[Decimal] = mapped_column(Numeric(3, 2), nullable=False, default=0)
    rating_count: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    price_range: Mapped[str | None] = mapped_column(String(20))
    delivery_fee: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False, default=0)
    delivery_time_min: Mapped[int | None] = mapped_column(SmallInteger, default=20)
    delivery_time_max: Mapped[int | None] = mapped_column(SmallInteger, default=40)
    is_featured: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    is_open: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    opening_hours: Mapped[str | None] = mapped_column(Text)
    # Extra prep minutes while the kitchen is busier than usual (owner sets
    # it manually today — an opening_hours parser comes later).
    busy_extra_minutes: Mapped[int | None] = mapped_column(SmallInteger, default=0)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    category: Mapped[Category] = relationship(back_populates="restaurants")
    owner: Mapped[User | None] = relationship(back_populates="restaurants")
    menu_items: Mapped[list["MenuItem"]] = relationship(
        back_populates="restaurant", cascade="all, delete-orphan"
    )


class MenuItem(Base):
    __tablename__ = "menu_items"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    restaurant_id: Mapped[int] = mapped_column(
        ForeignKey("restaurants.id"), nullable=False, index=True
    )
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    description: Mapped[str | None] = mapped_column(String(200))
    price: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False, default=0)
    calories: Mapped[int | None] = mapped_column(Integer)
    image_url: Mapped[str | None] = mapped_column(Text)
    tag: Mapped[str | None] = mapped_column(String(60))
    is_bestseller: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    is_available: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    restaurant: Mapped[Restaurant] = relationship(back_populates="menu_items")


class Favorite(Base):
    __tablename__ = "favorites"

    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), primary_key=True)
    restaurant_id: Mapped[int] = mapped_column(
        ForeignKey("restaurants.id"), primary_key=True
    )
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)


class Barangay(Base):
    __tablename__ = "barangays"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    name: Mapped[str] = mapped_column(String(120), nullable=False, unique=True)
    delivery_fee: Mapped[Decimal | None] = mapped_column(Numeric(6, 2))
    is_deliverable: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)


class DeliveryMode(Base):
    __tablename__ = "delivery_modes"

    restaurant_id: Mapped[int] = mapped_column(
        ForeignKey("restaurants.id"), primary_key=True
    )
    mode: Mapped[str] = mapped_column(String(20), nullable=False, default="flat")


class Cart(Base):
    __tablename__ = "carts"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id"), nullable=False, unique=True
    )
    restaurant_id: Mapped[int | None] = mapped_column(ForeignKey("restaurants.id"))
    promo_code: Mapped[str | None] = mapped_column(String(40))
    updated_at: Mapped[datetime | None] = mapped_column(default=utcnow, onupdate=utcnow)

    items: Mapped[list["CartItem"]] = relationship(
        back_populates="cart", cascade="all, delete-orphan", order_by="CartItem.id"
    )


class CartItem(Base):
    __tablename__ = "cart_items"
    __table_args__ = (
        CheckConstraint("quantity > 0 AND quantity < 100", name="ck_cart_qty"),
        UniqueConstraint("cart_id", "menu_item_id", name="uq_cart_item"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    cart_id: Mapped[int] = mapped_column(ForeignKey("carts.id"), nullable=False, index=True)
    menu_item_id: Mapped[int] = mapped_column(
        ForeignKey("menu_items.id"), nullable=False
    )
    quantity: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=1)

    cart: Mapped[Cart] = relationship(back_populates="items")
    menu_item: Mapped[MenuItem] = relationship()


class Order(Base):
    __tablename__ = "orders"
    __table_args__ = (
        Index("uq_orders_user_idempotency", "user_id", "idempotency_key", unique=True),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    restaurant_id: Mapped[int] = mapped_column(
        ForeignKey("restaurants.id"), nullable=False, index=True
    )
    address_id: Mapped[int | None] = mapped_column(ForeignKey("addresses.id"))
    status: Mapped[str] = mapped_column(
        String(30), nullable=False, default="pending", index=True
    )
    subtotal: Mapped[Decimal] = mapped_column(Numeric(8, 2), nullable=False, default=0)
    delivery_fee: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False, default=0)
    service_fee: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False, default=0)
    discount: Mapped[Decimal] = mapped_column(Numeric(8, 2), nullable=False, default=0)
    total: Mapped[Decimal] = mapped_column(Numeric(8, 2), nullable=False, default=0)
    promo_code: Mapped[str | None] = mapped_column(String(40))
    payment_method: Mapped[str] = mapped_column(String(20), nullable=False, default="cod")
    customer_note: Mapped[str | None] = mapped_column(String(300))
    idempotency_key: Mapped[str | None] = mapped_column(String(64))
    # P2: why it was cancelled (customer / owner / auto-cancel loop) and
    # the deadline by which a pending order must be accepted.
    cancel_reason: Mapped[str | None] = mapped_column(String(120))
    accept_by: Mapped[datetime | None] = mapped_column(DateTime())
    # --- IT 107 system fields, snapshotted at checkout -------------------
    # What the customer declared at the moment they ordered. Kept on the
    # order (not read live from the profile) so editing a profile later can
    # never rewrite what the kitchen was told.
    customer_allergies: Mapped[str | None] = mapped_column(String(100))
    customer_cuisine_preference: Mapped[str | None] = mapped_column(String(30))
    customer_delivery_landmark: Mapped[str | None] = mapped_column(String(100))
    placed_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow, index=True)
    delivered_at: Mapped[datetime | None] = mapped_column()

    customer: Mapped[User] = relationship(back_populates="orders")
    restaurant: Mapped[Restaurant] = relationship()
    address: Mapped[Address | None] = relationship()
    order_items: Mapped[list["OrderItem"]] = relationship(
        back_populates="order", cascade="all, delete-orphan"
    )
    history: Mapped[list["OrderStatusHistory"]] = relationship(
        back_populates="order", cascade="all, delete-orphan"
    )
    payment: Mapped["Payment | None"] = relationship(
        back_populates="order", uselist=False, cascade="all, delete-orphan"
    )
    review: Mapped["Review | None"] = relationship(
        back_populates="order", uselist=False, cascade="all, delete-orphan"
    )
    delivery: Mapped["Delivery | None"] = relationship(
        back_populates="order", uselist=False, cascade="all, delete-orphan"
    )


class OrderItem(Base):
    __tablename__ = "order_items"
    __table_args__ = (CheckConstraint("quantity > 0", name="ck_order_qty"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    order_id: Mapped[int] = mapped_column(ForeignKey("orders.id"), nullable=False, index=True)
    menu_item_id: Mapped[int] = mapped_column(
        ForeignKey("menu_items.id"), nullable=False
    )
    quantity: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=1)
    unit_price: Mapped[Decimal] = mapped_column(Numeric(6, 2), nullable=False)
    name_snapshot: Mapped[str | None] = mapped_column(String(120))

    order: Mapped[Order] = relationship(back_populates="order_items")
    menu_item: Mapped[MenuItem | None] = relationship()


class OrderStatusHistory(Base):
    __tablename__ = "order_status_history"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    order_id: Mapped[int] = mapped_column(ForeignKey("orders.id"), nullable=False, index=True)
    status: Mapped[str] = mapped_column(String(40), nullable=False)
    note: Mapped[str | None] = mapped_column(String(200))
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    order: Mapped[Order] = relationship(back_populates="history")


class Payment(Base):
    __tablename__ = "payments"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    order_id: Mapped[int] = mapped_column(
        ForeignKey("orders.id"), nullable=False, unique=True
    )
    method: Mapped[str] = mapped_column(String(20), nullable=False, default="cod")
    status: Mapped[str] = mapped_column(String(20), nullable=False, default="pending")
    amount: Mapped[Decimal] = mapped_column(Numeric(8, 2), nullable=False, default=0)
    reference_no: Mapped[str | None] = mapped_column(String(60))
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    order: Mapped[Order] = relationship(back_populates="payment")


class PromoCode(Base):
    __tablename__ = "promo_codes"
    __table_args__ = (
        CheckConstraint("discount_type IN ('percent', 'fixed')", name="ck_promo_type"),
        CheckConstraint("discount_value >= 0", name="ck_promo_value"),
    )

    code: Mapped[str] = mapped_column(String(40), primary_key=True)
    discount_type: Mapped[str] = mapped_column(
        String(10), nullable=False, default="percent"
    )
    discount_value: Mapped[Decimal] = mapped_column(
        Numeric(8, 2), nullable=False, default=0
    )
    min_order: Mapped[Decimal] = mapped_column(Numeric(8, 2), nullable=False, default=0)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    description: Mapped[str | None] = mapped_column(String(200))
    # P2: usage accounting — how often the code was applied and optional
    # lifetime/usage caps ("valid until", "first 50 uses").
    times_used: Mapped[int] = mapped_column(
        Integer, nullable=False, default=0, server_default=text("0")
    )
    expires_at: Mapped[datetime | None] = mapped_column(DateTime())
    max_uses: Mapped[int | None] = mapped_column(Integer)


class Review(Base):
    __tablename__ = "reviews"
    __table_args__ = (
        CheckConstraint("rating BETWEEN 1 AND 5", name="ck_review_rating"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    order_id: Mapped[int] = mapped_column(
        ForeignKey("orders.id"), nullable=False, unique=True
    )
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    restaurant_id: Mapped[int] = mapped_column(
        ForeignKey("restaurants.id"), nullable=False, index=True
    )
    rating: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    comment: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    order: Mapped[Order] = relationship(back_populates="review")
    user: Mapped[User] = relationship(back_populates="reviews")
    restaurant: Mapped[Restaurant] = relationship()


class Delivery(Base):
    __tablename__ = "deliveries"
    __table_args__ = (
        CheckConstraint(
            "status IN ('assigned', 'picked_up', 'delivered')",
            name="ck_delivery_status",
        ),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    order_id: Mapped[int] = mapped_column(
        ForeignKey("orders.id"), nullable=False, unique=True
    )
    rider_id: Mapped[int] = mapped_column(
        ForeignKey("riders.id"), nullable=False, index=True
    )
    status: Mapped[str] = mapped_column(String(20), nullable=False, default="assigned")
    picked_up_at: Mapped[datetime | None] = mapped_column()
    delivered_at: Mapped[datetime | None] = mapped_column()
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

    order: Mapped[Order] = relationship(back_populates="delivery")
    rider: Mapped[Rider] = relationship(back_populates="deliveries")


class AuditLog(Base):
    __tablename__ = "audit_logs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    actor_user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"))
    action: Mapped[str] = mapped_column(String(60), nullable=False, index=True)
    resource_type: Mapped[str | None] = mapped_column(String(40))
    resource_id: Mapped[str | None] = mapped_column(String(60))
    detail: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow, index=True)


class Notification(Base):
    """In-app inbox message (order updates, auto-cancel alerts, rider calls).

    Rows are read by the Flutter bell screen; nothing is emailed or pushed.
    """

    __tablename__ = "notifications"
    __table_args__ = (
        Index("ix_notifications_user_unread", "user_id", "is_read"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), nullable=False, index=True)
    title: Mapped[str] = mapped_column(String(120), nullable=False)
    body: Mapped[str | None] = mapped_column(String(500))
    order_id: Mapped[int | None] = mapped_column(ForeignKey("orders.id"))
    is_read: Mapped[bool] = mapped_column(
        Boolean, nullable=False, default=False, server_default=text("false")
    )
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow, index=True)


# =====================================================================
# IT 107 security layer (handout §5-§14)
#
# * activity_log        - append-only security trail (§13.4 event types)
# * otp_codes           - one-time passwords for register / login / reset (§6)
# * login_attempts      - consecutive failures per account (§8.3)
# * security_answers    - the three authentication questions, hashed (§5)
# * password_history    - last 3 password hashes (§11)
# * ip_blocks           - blocked IPs (§12 protection 5)
# * security_flags      - findings written by scripts/monitor.py (§14)
# =====================================================================


class ActivityLog(Base):
    """Append-only security event log (handout §13.4).

    ``username_typed`` is whatever the attacker typed - never trusted, and
    always escaped before it is displayed on the monitoring dashboard.
    """

    __tablename__ = "activity_log"
    __table_args__ = (
        Index("ix_activity_log_type_created", "event_type", "created_at"),
        Index("ix_activity_log_ip_created", "ip_address", "created_at"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    event_type: Mapped[str] = mapped_column(String(40), nullable=False, index=True)
    username_typed: Mapped[str | None] = mapped_column(String(120), index=True)
    user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True)
    ip_address: Mapped[str | None] = mapped_column(String(45), index=True)
    user_agent: Mapped[str | None] = mapped_column(String(255))
    details: Mapped[str | None] = mapped_column(String(500))
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow, index=True)


class OtpCode(Base):
    """A 6-digit one-time password (handout §6).

    The code itself is stored hashed - like a password - because it is a
    single-use secret. ``purpose`` keeps register / login / reset apart so
    one code can never unlock another flow.
    """

    __tablename__ = "otp_codes"
    __table_args__ = (
        Index("ix_otp_codes_purpose_target", "purpose", "target"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    code_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    purpose: Mapped[str] = mapped_column(String(20), nullable=False, index=True)
    #: username (register/login) or email (reset) the code was issued for
    target: Mapped[str] = mapped_column(String(255), nullable=False, index=True)
    user_id: Mapped[int | None] = mapped_column(ForeignKey("users.id"), index=True)
    expires_at: Mapped[datetime] = mapped_column(nullable=False, index=True)
    attempts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    used_at: Mapped[datetime | None] = mapped_column()
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow, index=True)


class LoginAttempt(Base):
    """Consecutive failed log-ins for one account (handout §8.3).

    A successful log-in resets the row, so the counter always means
    "failures in a row".
    """

    __tablename__ = "login_attempts"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    username: Mapped[str] = mapped_column(String(120), nullable=False, index=True)
    failures: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    locked_until: Mapped[datetime | None] = mapped_column()
    last_ip: Mapped[str | None] = mapped_column(String(45))
    updated_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)


class SecurityAnswer(Base):
    """The three authentication questions, answered at registration (§5).

    Answers are hashed (lowercased first) exactly like passwords, so a
    database dump does not reveal them.
    """

    __tablename__ = "security_answers"
    __table_args__ = (
        UniqueConstraint("user_id", "question_number", name="uq_answer_user_question"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id"), nullable=False, index=True
    )
    question_number: Mapped[int] = mapped_column(Integer, nullable=False)
    answer_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)


class PasswordHistory(Base):
    """The last 3 password hashes, so they cannot be reused (§11)."""

    __tablename__ = "password_history"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id"), nullable=False, index=True
    )
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow, index=True)


class IpBlock(Base):
    """An IP blocked after too many failures (handout §12, protection 5)."""

    __tablename__ = "ip_blocks"

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    ip_address: Mapped[str] = mapped_column(String(45), nullable=False, unique=True)
    failures: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    blocked_until: Mapped[datetime] = mapped_column(nullable=False, index=True)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)


class SecurityFlag(Base):
    """A finding written by scripts/monitor.py (handout §14).

    One row per pattern + target per day - the script never writes a
    duplicate.
    """

    __tablename__ = "security_flags"
    __table_args__ = (
        UniqueConstraint(
            "pattern", "target", "flag_date", name="uq_flag_pattern_target_day"
        ),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    pattern: Mapped[str] = mapped_column(String(40), nullable=False, index=True)
    severity: Mapped[str] = mapped_column(String(10), nullable=False, default="MED")
    target: Mapped[str] = mapped_column(String(120), nullable=False, index=True)
    summary: Mapped[str | None] = mapped_column(String(255))
    details: Mapped[str | None] = mapped_column(String(500))
    flag_date: Mapped[datetime] = mapped_column(nullable=False, index=True)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)
