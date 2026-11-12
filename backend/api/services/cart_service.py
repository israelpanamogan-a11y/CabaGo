"""Server-side cart, price/fee math, promo engine, checkout.

Business rules enforced here (not in the UI):

* one restaurant per basket — switching restaurants is a 409 unless the
  client explicitly confirms with ``confirm_replace``;
* every price, fee, discount and total is recalculated from the database;
* cash on delivery only for launch;
* checkout is idempotent: the same ``Idempotency-Key`` never creates two
  orders (a short-window equivalent guard protects keyless legacy clients);
* order items store a name snapshot so history survives menu edits.
* restaurants without an owner can't take orders (RESTAURANT_NO_OWNER).
* pending orders get an `accept_by` deadline; the maintenance loop
  auto-cancels the ones the kitchen misses.
"""
from __future__ import annotations

from datetime import timedelta
from decimal import ROUND_HALF_UP, Decimal

from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.exceptions import ApiError
from ..db.base import utcnow
from ..db.models import (
    Address,
    AppSetting,
    Cart,
    CartItem,
    MenuItem,
    Order,
    OrderItem,
    OrderStatusHistory,
    Payment,
    PromoCode,
    Restaurant,
    User,
)
from ..serializers import serialize_menu_item
from . import notification_service
from .address_service import cabadbaran_barangay, compute_delivery_fee


def P(value) -> Decimal:
    """Money quantizer — always 2 decimals, ROUND_HALF_UP."""
    return Decimal(str(value)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)


def get_setting(db: Session, key: str, default: str) -> str:
    row = db.get(AppSetting, key)
    return row.value if row else default


# ---- cart helpers ---------------------------------------------------

def get_or_create_cart(db: Session, user: User) -> Cart:
    cart = db.scalar(select(Cart).where(Cart.user_id == user.id))
    if not cart:
        cart = Cart(user_id=user.id)
        db.add(cart)
        db.commit()
        db.refresh(cart)
    return cart


def _default_address(db: Session, user: User) -> Address | None:
    return db.scalar(
        select(Address)
        .where(Address.user_id == user.id)
        .order_by(Address.is_default.desc(), Address.id)
        .limit(1)
    )


def _cart_lines(db: Session, cart: Cart) -> tuple[list[dict], Decimal]:
    items: list[dict] = []
    subtotal = Decimal("0.00")
    for cart_item in cart.items:
        menu_item = db.get(MenuItem, cart_item.menu_item_id)
        if not menu_item or menu_item.restaurant_id != cart.restaurant_id:
            continue
        line = P(menu_item.price) * cart_item.quantity
        subtotal += line
        view = serialize_menu_item(menu_item)
        view["id"] = cart_item.id  # CartItem PK — PATCH/DELETE target
        view["menu_item_id"] = cart_item.menu_item_id
        view["quantity"] = cart_item.quantity
        view["line_total"] = float(P(line))
        items.append(view)
    return items, P(subtotal)


def load_cart_json(
    db: Session,
    cart: Cart,
    user: User,
    address: Address | None = None,
) -> dict:
    """Full cart state for the Flutter basket card."""
    items, subtotal = _cart_lines(db, cart)
    restaurant = db.get(Restaurant, cart.restaurant_id) if cart.restaurant_id else None

    delivery_fee = Decimal("0.00")
    service_fee = Decimal(
        get_setting(db, "service_fee", f"{get_settings().service_fee_default:.2f}")
    ).quantize(Decimal("0.01"))
    eta = None

    if restaurant:
        selected = address or _default_address(db, user)
        delivery_fee = P(
            compute_delivery_fee(
                db, restaurant, selected.barangay if selected else None
            )
        )
        mins = (restaurant.delivery_time_min, restaurant.delivery_time_max)
        eta = {"min": mins[0], "max": mins[1], "label": f"{mins[0]}\u2013{mins[1]} min"}

    promo = _evaluate_promo(db, cart.promo_code, subtotal) if cart.promo_code else None
    discount = P(promo["discount"]) if promo else Decimal("0.00")
    total = subtotal - discount + delivery_fee + service_fee

    return {
        "restaurant_id": cart.restaurant_id,
        "restaurant_name": restaurant.name if restaurant else None,
        "items": items,
        "item_count": sum(item["quantity"] for item in items),
        "promo_code": promo.get("code") if promo else None,
        "totals": {
            "subtotal": float(P(subtotal)),
            "delivery_fee": float(delivery_fee),
            "service_fee": float(service_fee),
            "discount": float(discount),
            "total": float(P(total)),
        },
        "eta": eta,
    }


def add_item(
    db: Session,
    user: User,
    menu_item_id: int,
    quantity: int,
    confirm_replace: bool = False,
) -> dict:
    menu_item = db.get(MenuItem, menu_item_id)
    if not menu_item or not menu_item.is_available:
        raise ApiError(
            400, "That dish isn't available right now.", code="ITEM_UNAVAILABLE"
        )
    if not menu_item.restaurant or not menu_item.restaurant.is_active:
        raise ApiError(404, "Restaurant not found.")

    cart = get_or_create_cart(db, user)

    # Single-restaurant rule: never silently discard another basket.
    if cart.restaurant_id and cart.restaurant_id != menu_item.restaurant_id:
        if not confirm_replace:
            current = db.get(Restaurant, cart.restaurant_id)
            current_name = current.name if current else "another restaurant"
            raise ApiError(
                409,
                f"Your basket already has items from {current_name}. "
                f"Clear it to order from {menu_item.restaurant.name}?",
                errors={
                    "cart": ["CART_RESTAURANT_CONFLICT"],
                    "current_restaurant": [current_name],
                    "requested_restaurant": [menu_item.restaurant.name],
                },
                code="CART_RESTAURANT_CONFLICT",
            )
        cart.items.clear()
        cart.promo_code = None
        db.flush()

    cart.restaurant_id = menu_item.restaurant_id

    existing = db.scalar(
        select(CartItem).where(
            CartItem.cart_id == cart.id,
            CartItem.menu_item_id == menu_item.id,
        )
    )
    if existing:
        existing.quantity = min(existing.quantity + quantity, 99)
    else:
        db.add(
            CartItem(cart_id=cart.id, menu_item_id=menu_item.id, quantity=quantity)
        )
    db.commit()
    db.refresh(cart)
    return load_cart_json(db, get_or_create_cart(db, user), user)


def update_item(db: Session, user: User, cart_item_id: int, quantity: int) -> dict:
    cart = get_or_create_cart(db, user)
    cart_item = db.get(CartItem, cart_item_id)
    if not cart_item or cart_item.cart_id != cart.id:
        raise ApiError(404, "Cart item not found.")
    cart_item.quantity = quantity
    db.commit()
    db.refresh(cart)
    return load_cart_json(db, cart, user)


def remove_item(db: Session, user: User, cart_item_id: int) -> dict:
    cart = get_or_create_cart(db, user)
    cart_item = db.get(CartItem, cart_item_id)
    if not cart_item or cart_item.cart_id != cart.id:
        raise ApiError(404, "Cart item not found.")
    db.delete(cart_item)
    db.flush()
    if not db.scalars(select(CartItem).where(CartItem.cart_id == cart.id)).first():
        cart.restaurant_id = None
        cart.promo_code = None
    db.commit()
    db.refresh(cart)
    return load_cart_json(db, cart, user)


def clear_cart(db: Session, user: User) -> None:
    cart = get_or_create_cart(db, user)
    cart.items.clear()
    cart.restaurant_id = None
    cart.promo_code = None
    db.commit()


# ---- promo engine ---------------------------------------------------

def _evaluate_promo(db: Session, code: str | None, subtotal: Decimal):
    if not code:
        return None
    promo = db.scalar(
        select(PromoCode).where(
            PromoCode.code == code.upper(), PromoCode.is_active.is_(True)
        )
    )
    if not promo:
        raise ApiError(
            400, f"Promo code {code} isn't available.", code="PROMO_INVALID"
        )
    if promo.expires_at and promo.expires_at < utcnow():
        raise ApiError(
            400,
            f"Promo code {promo.code} has expired.",
            code="PROMO_EXPIRED",
        )
    if promo.max_uses is not None and promo.times_used >= promo.max_uses:
        raise ApiError(
            400,
            f"Promo code {promo.code} has reached its usage limit.",
            code="PROMO_EXHAUSTED",
        )
    if subtotal < P(promo.min_order):
        raise ApiError(
            400,
            f"Promo needs a minimum order of ₱{P(promo.min_order):.2f}.",
            code="PROMO_MIN_ORDER",
        )
    if promo.discount_type == "percent":
        discount = subtotal * P(promo.discount_value) / 100
    else:
        discount = P(promo.discount_value)
    discount = min(discount, subtotal)
    return {
        "code": promo.code,
        "discount": float(P(discount)),
        "description": promo.description,
    }


def apply_promo(db: Session, user: User, code: str | None) -> dict:
    cart = get_or_create_cart(db, user)
    view = load_cart_json(db, cart, user)
    subtotal = P(view["totals"]["subtotal"])
    promo = _evaluate_promo(db, code, subtotal)
    cart.promo_code = promo["code"] if promo else None
    db.commit()
    db.refresh(cart)
    return {"promo": promo, "cart": load_cart_json(db, cart, user)}


# ---- checkout -------------------------------------------------------

def checkout(
    db: Session,
    user: User,
    data: dict,
    idempotency_key: str | None = None,
) -> tuple[Order, bool]:
    """Create the order from the server-side cart.

    Returns ``(order, created)`` — a replay returns the original order with
    ``created=False`` so the client can treat it as success.
    """
    key = (idempotency_key or data.get("idempotency_key") or "").strip() or None
    if not key:
        raise ApiError(
            400,
            "Send an Idempotency-Key header so a retried checkout can't create "
            "a duplicate order.",
            errors={"idempotency_key": ["required"]},
            code="IDEMPOTENCY_KEY_REQUIRED",
        )
    if len(key) > 64:
        raise ApiError(
            400,
            "Idempotency-Key is too long (max 64 characters).",
            errors={"idempotency_key": ["max 64"]},
            code="VALIDATION",
        )

    # Fast replay path.
    existing = db.scalar(
        select(Order).where(Order.user_id == user.id, Order.idempotency_key == key)
    )
    if existing:
        return existing, False

    # Launch payment policy — explicit so the client can show a clear message.
    payment_method = (data.get("payment_method") or "cod").strip().lower()
    if payment_method != "cod":
        raise ApiError(
            400,
            "Cash on delivery is the only payment method available right now.",
            errors={"payment_method": ["cod only"]},
            code="PAYMENT_METHOD_UNAVAILABLE",
        )

    cart = get_or_create_cart(db, user)
    if not cart.items or not cart.restaurant_id:
        raise ApiError(400, "Your basket is empty.", code="CART_EMPTY")

    restaurant = db.get(Restaurant, cart.restaurant_id)
    if not restaurant or not restaurant.is_active or not restaurant.is_open:
        raise ApiError(
            400,
            "That restaurant is not accepting orders right now.",
            code="RESTAURANT_CLOSED",
        )
    # A storefront nobody manages can never accept/prepare the order, so
    # it may not take new ones either.
    if not restaurant.owner_user_id:
        raise ApiError(
            400,
            "That restaurant isn't managed yet and can't take orders.",
            code="RESTAURANT_NO_OWNER",
        )

    address = db.get(Address, data["address_id"])
    if not address or address.user_id != user.id:
        raise ApiError(
            400,
            "Choose a valid delivery address.",
            errors={"address_id": ["invalid"]},
            code="INVALID_ADDRESS",
        )

    # Delivery-area gate — Cabadbaran City only.
    cabadbaran_barangay(db, address.barangay)

    if data.get("promo_code"):
        cart.promo_code = data["promo_code"].strip().upper()
        db.flush()

    cart_view = load_cart_json(db, cart, user, address=address)
    totals = cart_view["totals"]
    line_items = cart_view["items"]

    # Deadline the kitchen must accept within — driven by app_settings.
    try:
        accept_minutes = max(
            1, int(float(get_setting(db, "order_accept_timeout_min", "15")))
        )
    except (TypeError, ValueError):
        accept_minutes = 15
    accept_by = utcnow() + timedelta(minutes=accept_minutes)

    order = Order(
        user_id=user.id,
        restaurant_id=restaurant.id,
        address_id=address.id,
        status="pending",
        subtotal=P(totals["subtotal"]),
        delivery_fee=P(totals["delivery_fee"]),
        service_fee=P(totals["service_fee"]),
        discount=P(totals["discount"]),
        total=P(totals["total"]),
        promo_code=cart.promo_code,
        payment_method="cod",
        customer_note=data.get("customer_note"),
        idempotency_key=key,
        accept_by=accept_by,
        placed_at=utcnow(),
        # --- IT 107 system fields, frozen at the moment of ordering -----
        # Snapshot, not a live read: if the customer edits their profile
        # later, the kitchen must still see what they declared for THIS
        # order. The contact number is deliberately not copied - it stays
        # encrypted on the user row.
        customer_allergies=(user.allergies or None),
        customer_cuisine_preference=(user.cuisine_preference or None),
        customer_delivery_landmark=(
            address.landmark or user.delivery_landmark or None
        ),
    )
    db.add(order)
    db.flush()

    for item in line_items:
        menu_item = db.get(MenuItem, item["menu_item_id"])
        db.add(
            OrderItem(
                order_id=order.id,
                menu_item_id=item["menu_item_id"],
                quantity=item["quantity"],
                unit_price=P(item["price"]),
                name_snapshot=(menu_item.name if menu_item else item["name"])[:120],
            )
        )

    db.add(
        OrderStatusHistory(
            order_id=order.id,
            status="pending",
            note="Order placed. Waiting for the kitchen to accept.",
        )
    )

    # COD payment row starts 'pending'; it settles on delivery.
    db.add(
        Payment(
            order_id=order.id,
            method="cod",
            status="pending",
            amount=P(totals["total"]),
        )
    )

    # The promo actually applied to this order uses one charge of its
    # lifetime/usage caps.
    if cart.promo_code:
        promo_row = db.get(PromoCode, cart.promo_code)
        if promo_row:
            promo_row.times_used = (promo_row.times_used or 0) + 1

    # Kitchen call: the owner's inbox shows the new order immediately.
    notification_service.notify(
        db,
        restaurant.owner_user_id,
        f"New order #{order.id} for {restaurant.name}",
        body=f"₱{P(totals['total']):.2f} — accept within {accept_minutes} min.",
        order_id=order.id,
    )

    cart.items.clear()
    cart.restaurant_id = None
    cart.promo_code = None

    try:
        db.commit()
    except IntegrityError:
        # Two concurrent requests with the same key: the unique index wins,
        # the loser returns the winner's order.
        db.rollback()
        if key:
            existing = db.scalar(
                select(Order).where(
                    Order.user_id == user.id, Order.idempotency_key == key
                )
            )
            if existing:
                return existing, False
        raise

    db.refresh(order)
    return order, True


def order_or_404(db: Session, order_id: int, user: User | None = None) -> Order:
    """Ownership-aware fetch used by the cancel endpoint."""
    order = db.get(Order, order_id)
    if not order:
        raise ApiError(404, "Order not found.")
    if user is None:
        return order
    role = user.role_name
    allowed = (
        role == "admin"
        or (role == "customer" and order.user_id == user.id)
        or (
            role == "restaurant"
            and order.restaurant
            and order.restaurant.owner_user_id == user.id
        )
        or (
            role == "rider"
            and order.delivery
            and user.rider_profile
            and order.delivery.rider_id == user.rider_profile.id
        )
    )
    if not allowed:
        raise ApiError(404, "Order not found.")
    return order

# ---- reorder ---------------------------------------------------------

def reorder(db: Session, user: User, order: Order) -> dict:
    """Rebuild the basket from a past order.

    Clears the current basket (same "start a new basket?" semantics as
    ``confirm_replace``), re-adds every dish that is still available from
    the same restaurant and reports the ones that had to be skipped:

    * restaurant gone or deactivated      -> 404 RESTAURANT_UNAVAILABLE
    * restaurant closed                   -> 400 RESTAURANT_CLOSED
    * dish unavailable / menu item removed -> skipped (listed in response)
    * dish moved to another restaurant    -> skipped
    """
    restaurant = db.get(Restaurant, order.restaurant_id)
    if not restaurant or not restaurant.is_active:
        raise ApiError(
            404, "That restaurant is no longer available.",
            code="RESTAURANT_UNAVAILABLE",
        )
    if not restaurant.is_open:
        raise ApiError(
            400, "That restaurant is not accepting orders right now.",
            code="RESTAURANT_CLOSED",
        )

    cart = get_or_create_cart(db, user)
    cart.items.clear()
    cart.restaurant_id = restaurant.id
    cart.promo_code = None
    db.flush()

    added: list[str] = []
    skipped: list[dict] = []
    for order_item in order.order_items:
        menu_item = db.get(MenuItem, order_item.menu_item_id)
        name = (
            order_item.name_snapshot
            or (menu_item.name if menu_item else None)
            or f"Dish #{order_item.menu_item_id}"
        )
        if (
            not menu_item
            or menu_item.restaurant_id != restaurant.id
            or not menu_item.is_available
        ):
            skipped.append(
                {"name": name, "reason": "Currently unavailable"}
            )
            continue
        existing = db.scalar(
            select(CartItem).where(
                CartItem.cart_id == cart.id,
                CartItem.menu_item_id == menu_item.id,
            )
        )
        if existing:
            existing.quantity = min(existing.quantity + order_item.quantity, 99)
        else:
            db.add(
                CartItem(
                    cart_id=cart.id,
                    menu_item_id=menu_item.id,
                    quantity=order_item.quantity,
                )
            )
        added.append(name)
    db.commit()
    db.refresh(cart)

    view = load_cart_json(db, cart, user)
    view["reordered_from"] = order.id
    view["added"] = added
    view["skipped"] = skipped
    return view
