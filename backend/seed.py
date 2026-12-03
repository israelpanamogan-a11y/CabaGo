"""CabaGo seeder — sample Cabadbaran restaurants, dishes, barangays, promos,
and one account per role.

Run with:  python seed.py            (inside backend/, venv active)
Idempotent: skips rows that already exist.
"""
import os

from sqlalchemy import select

from api.core.security import hash_password
from api.db.base import Base
from api.db.models import (
    Address, AppSetting, Barangay, Category, MenuItem, Order, OrderItem,
    OrderStatusHistory, Payment, PromoCode, Restaurant, Role, Rider, User,
)
from api.db.session import SessionLocal, engine

# ---------------------------------------------------------------------
# Cabadbaran City barangays (owner-confirmed 2026-11-07 - all deliverable).
# ---------------------------------------------------------------------
BARANGAYS = [
    "Antonio Luna", "Bay-ang", "Bayabas", "Caasinan", "Cabinet",
    "Calamba", "Calibunan", "Comagascas", "Concepcion", "Del Pilar",
    "Katugasan", "Kauswagan", "La Union", "Mabini", "Mahaba",
    "Poblacion 1", "Poblacion 2", "Poblacion 3", "Poblacion 4",
    "Poblacion 5", "Poblacion 6", "Poblacion 7", "Poblacion 8",
    "Poblacion 9", "Poblacion 10", "Poblacion 11", "Poblacion 12",
    "Puting Bato", "Sanghan", "Soriano", "Tolosa",
]
NO_DELIVERY = set()  # all 31 are deliverable

CATEGORY_SET = [
    ("all", "🔥", 0),
    ("burgers", "🍔", 1),
    ("pizza", "🍕", 2),
    ("healthy", "🥗", 3),
    ("asian", "🥬", 4),
    ("desserts", "🍰", 5),
]

RESTAURANTS = [
    {   # ── matches the landing.html featured card ──
        "name": "The Good Bowl", "cuisine": "Filipino",
        "tags": "Healthy · Bowls · Feel-good food",
        "description": "Feel-good bowls made with market-fresh ingredients.",
        "image_url": "https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=60",
        "badge": "LOCAL FAVORITE", "rating": 4.9, "rating_count": 214,
        "price_range": "₱65–250", "delivery_fee": 0, "delivery_time_min": 20,
        "delivery_time_max": 30, "category_name": "healthy", "is_featured": True,
    },
    {
        "name": "Bun & Beyond", "cuisine": "American",
        "tags": "American · Burgers · Comfort food",
        "description": "Smashed patties and crinkle fries, stacked high.",
        "image_url": "https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60",
        "badge": "20% OFF YOUR FIRST ORDER", "rating": 4.8, "rating_count": 168,
        "price_range": "₱75–200", "delivery_fee": 49, "delivery_time_min": 15,
        "delivery_time_max": 25, "category_name": "burgers", "is_featured": True,
    },
    {
        "name": "Plazza Kitchen", "cuisine": "Italian",
        "tags": "Italian · Wood-fired Pizza · Pasta",
        "description": "Neapolitan pies straight from a wood-fired oven.",
        "image_url": "https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60",
        "badge": "A NEIGHBORHOOD CLASSIC", "rating": 4.9, "rating_count": 312,
        "price_range": "₱200–450", "delivery_fee": 0, "delivery_time_min": 25,
        "delivery_time_max": 35, "category_name": "pizza", "is_featured": True,
    },
    {
        "name": "Kaon sa Cabadbaran", "cuisine": "Filipino",
        "tags": "Filipino · BBQ · Silog Plates",
        "description": "Homegrown Caraga flavors: pork BBQ, silog plates, and halo-halo.",
        "image_url": "https://images.unsplash.com/photo-1504674900247-0877df9cc836?auto=format&fit=crop&w=800&q=60",
        "badge": "MOST ORDERED ON CUSAYS", "rating": 4.7, "rating_count": 95,
        "price_range": "₱60–180", "delivery_fee": 35, "delivery_time_min": 20,
        "delivery_time_max": 35, "category_name": "asian", "is_featured": False,
    },
    {
        "name": "Cabadbaran Sweet Spot", "cuisine": "Filipino",
        "tags": "Desserts · Milk tea · Cakes",
        "description": "Sweet liveable desserts: leche flan cakes, milk tea, and kakanin.",
        "image_url": "https://images.unsplash.com/photo-1488477181946-6428a0291777?auto=format&fit=crop&w=800&q=60",
        "badge": "SWEET DEALS", "rating": 4.8, "rating_count": 120,
        "price_range": "₱50–160", "delivery_fee": 29, "delivery_time_min": 15,
        "delivery_time_max": 30, "category_name": "desserts", "is_featured": False,
    },
]

MENU_ITEMS = {
    "The Good Bowl": [
        ("Salmon sunshine bowl", "Lemon rice · citrus glaze", 245.00, 620,
         "https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=60",
         "BESTSELLER", True),
        ("Harvest crunch salad", "Crisper greens · citrus vinaigrette", 195.00, 430,
         "https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?auto=format&fit=crop&w=800&q=60",
         "FRESH PICK", False),
        ("Homemade lemonade", "Fresh · 16oz", 65.00, 110, None, None, False),
    ],
    "Bun & Beyond": [
        ("Double smash burger", "Smashed patties · secret sauce · fries",
         189.00, 720,
         "https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60",
         "COMFORT PICK", True),
        ("Crinkle-cut fries", "Golden, salted, addictive", 89.00, 340, None,
         None, False),
        ("Cookies & cream shake", "Hand-mixed · 12oz", 95.00, 380, None,
         None, False),
    ],
    "Plazza Kitchen": [
        ("Wood-fired margherita", "San Marzano · fior di latte", 225.00, 580,
         "https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60",
         "LOCAL ITALIAN", True),
        ("Burrata rigatoni", "Pan-seared · burrata crown", 285.00, 610,
         "https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=60",
         "CULT FAVE", False),
    ],
    "Kaon sa Cabadbaran": [
        ("Pork BBQ platter", "10 sticks · atchara + rice", 180.00, 640, None,
         "BESTSELLER", True),
        ("Tapsilog breakfast", "Marinated beef · garlic rice · egg", 120.00,
         550, None, "ALL-DAY SILSI", False),
    ],
    "Cabadbaran Sweet Spot": [
        ("Leche flan cake slice", "Caramelized · very creamy", 90.00, 320,
         None, "TOP PICK", True),
        ("Brown sugar milk tea", "Minimal sugar · pearls", 85.00, 280, None,
         None, False),
    ],
}

PROMOS = [
    ("HELLOCABA", "fixed", 100.00, 500.00, True,
     "₱100 off your first order of ₱500+"),
    ("LUNCHLOVE", "percent", 25.00, 500.00, True,
     "Save 25% on lunch orders of ₱500+"),
]

ACCOUNTS = [
    # (email, password, full name, phone, role, username, extra)
    # The two demo customers use Gmail plus-addresses so the one-time codes
    # land in the same inbox the grader can open on demo day.
    ("hibikitsukigima+customer1@gmail.com", "Customer12345!",
     "Maria Clara Santos", "09123456789", "customer", "customer01", None),
    ("hibikitsukigima+customer2@gmail.com", "Customer23456!",
     "Jose Protacio Rizal", "09123456788", "customer", "customer02", None),
    ("owner@cabago.ph", "Owner12345", "Amber Goodbasket", "09123456781",
     "restaurant", "owner01", {"restaurant_name": "The Good Bowl"}),
    # One owner per seeded storefront, so every restaurant in Discover can
    # actually take an order (an unmanaged store is refused at checkout).
    ("owner2@cabago.ph", "Owner12345", "Bianca Buns", "09123456783",
     "restaurant", "owner02", {"restaurant_name": "Bun & Beyond"}),
    ("owner3@cabago.ph", "Owner12345", "Paolo Plazza", "09123456784",
     "restaurant", "owner03", {"restaurant_name": "Plazza Kitchen"}),
    ("owner4@cabago.ph", "Owner12345", "Karlo Kaon", "09123456785",
     "restaurant", "owner04", {"restaurant_name": "Kaon sa Cabadbaran"}),
    ("owner5@cabago.ph", "Owner12345", "Sofia Sweet", "09123456786",
     "restaurant", "owner05", {"restaurant_name": "Cabadbaran Sweet Spot"}),
    ("rider@cabago.ph", "Rider12345", "Rocky Patrolla", "09123456782",
     "rider", "rider01", {"vehicle": "Motorcycle", "plate_number": "AGN-4321"}),
    ("admin@cabago.ph", "Admin12345", "CabaGo Admin", "09123456780",
     "admin", "admin01", None),
]

#: Demo answers for the three seeded authentication questions (handout §5).
#: They are the same for every demo account so the recovery flow can be
#: shown live without memorising four different sets.
DEMO_ANSWERS = ("Rizal Street", "Sinigang", "Maria Santos")

#: The IT 107 system-defined fields for the demo customer, so the demo can
#: show what they are for: the kitchen sees the allergy warning, the rider
#: gets the landmark and the phone number, and Discover leads with
#: Filipino kitchens.
DEMO_SYSTEM_FIELDS = {
    "hibikitsukigima+customer1@gmail.com": {
        "cuisine_preference": "Filipino",
        "allergies": "Shellfish, Peanuts",
        "delivery_landmark": "near 7-Eleven",
    },
    "hibikitsukigima+customer2@gmail.com": {
        "cuisine_preference": "Filipino",
        "allergies": "None",
        "delivery_landmark": "beside the barangay hall",
    },
}


def seed_database(with_demo_orders: bool = False) -> None:
    # Bootstrap: creates missing tables so `python seed.py` works without
    # running Alembic first. Alembic remains the canonical workflow
    # (`alembic upgrade head`); create_all is idempotent.
    Base.metadata.create_all(bind=engine)
    with SessionLocal() as db:
        _seed_definitions(db)
        _seed_accounts(db)
        if with_demo_orders:
            _seed_demo_order(db)
        db.commit()


def _seed_definitions(db):
    # roles
    for name in ("customer", "restaurant", "rider", "admin"):
        if not db.scalar(select(Role).where(Role.name == name)):
            db.add(Role(name=name))
    db.commit()

    # categories (cravings chips — 'all' is the landing UI default chip)
    for name, icon, order in CATEGORY_SET:
        if not db.scalar(select(Category).where(Category.name == name)):
            db.add(Category(name=name, icon=icon, sort_order=order))
    db.commit()

    # barangays + delivery fees (per-barangay mode ready to switch on)
    for name in BARANGAYS:
        if not db.scalar(select(Barangay).where(Barangay.name == name)):
            db.add(Barangay(
                name=name,
                delivery_fee=29.00 if name not in NO_DELIVERY else None,
                is_deliverable=name not in NO_DELIVERY))
    db.commit()

    # platform settings
    for key, value in (
        ("delivery_mode", "flat"),
        ("service_fee", "45.00"),
        ("rider_payout", "30.00"),
        ("order_accept_timeout_min", "15"),
        ("order_pickup_timeout_min", "30"),
    ):
        if not db.get(AppSetting, key):
            db.add(AppSetting(key=key, value=value))
    db.commit()

    # promos
    for code, dtype, value, min_order, active, desc in PROMOS:
        if not db.get(PromoCode, code):
            db.add(PromoCode(code=code, discount_type=dtype,
                             discount_value=value, min_order=min_order,
                             is_active=active, description=desc))
    db.commit()

    # restaurants + menu items
    for spec in RESTAURANTS:
        if db.scalar(select(Restaurant).where(Restaurant.name == spec["name"])):
            continue
        data = dict(spec)
        category = db.scalar(
            select(Category).where(Category.name == data.pop("category_name")))
        db.add(Restaurant(category_id=category.id, **data))
    db.commit()

    for restaurant_name, dishes in MENU_ITEMS.items():
        restaurant = db.scalar(
            select(Restaurant).where(Restaurant.name == restaurant_name))
        for name, desc, price, cal, img, tag, bestseller in dishes:
            if not db.scalar(select(MenuItem).where(
                    MenuItem.restaurant_id == restaurant.id,
                    MenuItem.name == name)):
                db.add(MenuItem(
                    restaurant_id=restaurant.id, name=name, description=desc,
                    price=price, calories=cal, image_url=img, tag=tag,
                    is_bestseller=bestseller))
    db.commit()


def _seed_accounts(db):
    role_map = {r.name: r for r in db.scalars(select(Role)).all()}
    from api.core.encryption import blind_index, encrypt_field, mask_phone
    from api.core.seed_values import AUTH_QUESTION_NUMBERS
    from api.db.base import utcnow
    from api.db.models import PasswordHistory, SecurityAnswer

    for email, password, full_name, phone, role_name, username, extra in ACCOUNTS:
        # Match on the username too: an account whose email changed since
        # it was seeded (e.g. a demo rider pointed at a real inbox) must be
        # backfilled, not re-inserted - a second insert would clash on the
        # unique username.
        user = db.scalar(select(User).where(User.email == email))
        if user is None:
            user = db.scalar(select(User).where(User.username == username))
        if user:
            # Keep an existing demo account usable with the new flows:
            # it needs a seeded-length username, a verified email and the
            # three authentication answers.
            _backfill_security(db, user, username, phone, password)
            _backfill_address_landmark(db, user, email)
            continue
        user = User(
            full_name=full_name,
            first_name=full_name.split(" ")[0],
            last_name=full_name.split(" ")[-1],
            email=email,
            username=username,
            # The real number is encrypted (protection 13); the plain
            # column only keeps a masked hint.
            phone=mask_phone(phone),
            phone_ciphertext=encrypt_field(phone),
            phone_index=blind_index(phone),
            role_id=role_map[role_name].id,
            password_hash=hash_password(password),
            # Demo accounts are pre-verified so they can sign in.
            email_verified_at=utcnow(),
            privacy_consent_at=utcnow(),
            # The IT 107 system fields, for the demo customer.
            **DEMO_SYSTEM_FIELDS.get(email, {}),
        )
        db.add(user)
        db.commit()

        _save_demo_answers(db, user)

        if role_name == "customer":
            db.add(Address(
                user=user, label="Home", street="M.R. Palma Street",
                apt="Purok 2", barangay="Poblacion 2",
                city="Cabadbaran City",
                # The IT 107 Delivery Landmark for this address.
                landmark=DEMO_SYSTEM_FIELDS.get(email, {}).get(
                    "delivery_landmark"),
                is_default=True))
        elif role_name == "rider":
            db.add(Rider(user_id=user.id, vehicle=extra["vehicle"],
                         plate_number=extra["plate_number"]))
        elif role_name == "restaurant" and extra:
            restaurant = db.scalar(select(Restaurant).where(
                Restaurant.name == extra["restaurant_name"]))
            restaurant.owner_user_id = user.id
        db.commit()


def _backfill_address_landmark(db, user, email):
    """Put the demo landmark on the demo customer's saved address.

    The address is where the rider looks, so this is what makes the
    landmark reach them on a live order.
    """
    landmark = DEMO_SYSTEM_FIELDS.get(email, {}).get("delivery_landmark")
    if not landmark:
        return
    addresses = db.scalars(
        select(Address).where(Address.user_id == user.id)
    ).all()
    if addresses and not any(a.landmark for a in addresses):
        addresses[0].landmark = landmark
        db.commit()


def _save_demo_answers(db, user):
    """Give a demo account the three seeded security answers."""
    from api.core.seed_values import AUTH_QUESTION_NUMBERS
    from api.db.models import SecurityAnswer

    existing = db.scalar(
        select(SecurityAnswer).where(SecurityAnswer.user_id == user.id)
    )
    if existing:
        return
    for number, answer in zip(AUTH_QUESTION_NUMBERS, DEMO_ANSWERS):
        db.add(
            SecurityAnswer(
                user_id=user.id,
                question_number=number,
                answer_hash=hash_password(answer.lower()),
            )
        )
    db.commit()


def _backfill_security(db, user, username, phone, password):
    """Bring an existing demo account up to date with the security model."""
    from api.core.encryption import blind_index, encrypt_field, mask_phone
    from api.db.base import utcnow

    changed = False
    # Demo accounts get a username that satisfies the seeded rules
    # (6-20 characters, starts with a letter).
    if user.username != username:
        user.username = username
        changed = True
    if user.email_verified_at is None:
        user.email_verified_at = utcnow()
        changed = True
    if user.privacy_consent_at is None:
        user.privacy_consent_at = utcnow()
        changed = True
    if not user.phone_ciphertext and phone:
        user.phone_ciphertext = encrypt_field(phone)
        user.phone_index = blind_index(phone)
        user.phone = mask_phone(phone)
        changed = True
    # The IT 107 system fields for the demo customer.
    for field, value in DEMO_SYSTEM_FIELDS.get(user.email, {}).items():
        if getattr(user, field, None) != value:
            setattr(user, field, value)
            changed = True
    if changed:
        db.commit()
    _save_demo_answers(db, user)


def _seed_demo_order(db):
    """A delivered 'last week lunch' order like the dashboard reorder band."""
    user = db.scalar(select(User).where(
        User.email == "hibikitsukigima+customer1@gmail.com"))
    if db.scalar(select(Order).where(Order.user_id == user.id)):
        return

    restaurant = db.scalar(
        select(Restaurant).where(Restaurant.name == "The Good Bowl"))
    order = Order(user_id=user.id, restaurant_id=restaurant.id,
                  status="delivered",
                  subtotal=505.00, delivery_fee=0.00, service_fee=45.00,
                  discount=126.25, total=423.75, promo_code="LUNCHLOVE",
                  payment_method="cod")
    db.add(order)
    db.flush()

    for name, qty, price in (("Salmon sunshine bowl", 1, 245.00),
                             ("Harvest crunch salad", 1, 195.00),
                             ("Homemade lemonade", 1, 65.00)):
        item = db.scalar(select(MenuItem).where(
            MenuItem.restaurant_id == restaurant.id, MenuItem.name == name))
        db.add(OrderItem(order_id=order.id, menu_item_id=item.id,
                         quantity=qty, unit_price=price, name_snapshot=name))

    db.add(Payment(order_id=order.id, method="cod", status="paid",
                   amount=423.75))
    db.add(OrderStatusHistory(order_id=order.id, status="delivered",
                              note="Enjoyed 7 days ago — reorder any time."))
    db.commit()


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description="CabaGo demo seeder")
    parser.add_argument(
        "--reset",
        action="store_true",
        help="DROP every table first, then reseed (fresh demo state).",
    )
    args = parser.parse_args()

    if args.reset:
        from api.core.config import get_settings

        if get_settings().is_production and os.getenv("ALLOW_PROD_RESET") != "yes":
            print("[REFUSED] --reset with ENV=production would wipe live data.")
            print("          Set ALLOW_PROD_RESET=yes only if you really mean it.")
            raise SystemExit(1)
        print("[RESET] Dropping all tables…")
        Base.metadata.drop_all(bind=engine)

    with_demo = os.getenv("SEED_DEMO_ORDER", "").lower() in ("1", "true", "yes")
    seed_database(with_demo_orders=with_demo)
    print("[OK] Seeded: roles, categories, barangays, accounts, restaurants,"
          " dishes, promos.")
    print("     Demo accounts:")
    for email, password, _, _, role, username, _ in ACCOUNTS:
        print(f"     [{role:10s}] {email} / {password}  (user: {username})")
