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
    phone: Mapped[str | None] = mapped_column(String(20))
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    role_id: Mapped[int] = mapped_column(ForeignKey("roles.id"), nullable=False, index=True)
    is_active: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)
    created_at: Mapped[datetime] = mapped_column(nullable=False, default=utcnow)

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
