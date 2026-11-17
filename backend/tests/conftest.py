"""Pytest fixtures.

Tests run against an in-memory SQLite database created from the same
SQLAlchemy models the API uses, so no PostgreSQL server is required.
"""
from __future__ import annotations

import os

os.environ.setdefault("MAINTENANCE_INTERVAL_SECONDS", "0")
# bcrypt's cost factor is a brute-force defence, not a correctness
# property. The suite hashes ~30 passwords per test, so at the production
# cost (12) the run takes ~15 minutes. Four rounds keeps the same API
# and the same hashes - just cheap.
os.environ.setdefault("BCRYPT_ROUNDS", "4")
# Never touch a real mail server during tests, even if the developer's
# backend/.env has SMTP filled in for the demo. An explicit empty host wins
# over the .env value, so every code goes to backend/outbox instead.
os.environ["SMTP_HOST"] = ""
os.environ["SMTP_USER"] = ""
os.environ["SMTP_PASSWORD"] = ""

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from api.core.rate_limit import login_limiter
from api.core.security import hash_password
from api.db.base import Base, utcnow
from api.db.models import (
    AppSetting,
    Barangay,
    Cart,
    Category,
    MenuItem,
    PromoCode,
    Restaurant,
    Rider,
    Role,
    User,
)
from api.db.session import get_db
from api.main import create_app

from tests.helpers import TEST_PASSWORD

engine = create_engine(
    "sqlite+pysqlite:///:memory:",
    connect_args={"check_same_thread": False},
    poolclass=StaticPool,
)
TestingSessionLocal = sessionmaker(
    bind=engine,
    autoflush=False,
    autocommit=False,
    expire_on_commit=False,
)

PASSWORD_HASH = hash_password(TEST_PASSWORD)


@pytest.fixture(scope="session", autouse=True)
def _schema():
    Base.metadata.create_all(engine)
    yield
    Base.metadata.drop_all(engine)


@pytest.fixture(autouse=True)
def _clean_db():
    with engine.begin() as conn:
        for table in reversed(Base.metadata.sorted_tables):
            conn.execute(table.delete())
    login_limiter.reset()
    from api.services.captcha_service import captcha_store

    captcha_store.reset()
    from tests.helpers import clean_outbox

    clean_outbox()
    yield


@pytest.fixture()
def db():
    session = TestingSessionLocal()
    try:
        yield session
    finally:
        session.close()


@pytest.fixture()
def client():
    app = create_app()

    def override_get_db():
        session = TestingSessionLocal()
        try:
            yield session
        finally:
            session.close()

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app, raise_server_exceptions=False) as test_client:
        yield test_client
    app.dependency_overrides.clear()


@pytest.fixture()
def seed(db):
    """Two active restaurants (one owned by owner1, one by owner2), one
    closed restaurant, dishes (one unavailable), barangays, promo, settings,
    and one account per role (+ a second customer/rider)."""
    roles = {name: Role(name=name) for name in ("customer", "restaurant", "rider", "admin")}
    db.add_all(roles.values())
    db.flush()

    def user(name: str, email: str, role: str) -> User:
        # The log-in flow needs a verified email, a username and the
        # seeded security answers, so the fixture builds a complete
        # account - just like a real registration would.
        local = email.split("@")[0].replace(".", "").replace("-", "")
        return User(
            full_name=name,
            first_name=name.split(" ")[0],
            last_name=name.split(" ")[-1],
            email=email,
            username=(local + "01")[:20],
            email_verified_at=utcnow(),
            privacy_consent_at=utcnow(),
            phone=None,
            password_hash=PASSWORD_HASH,
            role_id=roles[role].id,
            is_active=True,
        )

    customer = user("Casey Customer", "customer@test.ph", "customer")
    customer2 = user("Cara Other", "customer2@test.ph", "customer")
    owner1 = user("Olive Owner", "owner1@test.ph", "restaurant")
    owner2 = user("Oscar Owner", "owner2@test.ph", "restaurant")
    rider1 = user("Riley Rider", "rider1@test.ph", "rider")
    rider2 = user("Robin Rider", "rider2@test.ph", "rider")
    admin = user("Ada Admin", "admin@test.ph", "admin")
    db.add_all([customer, customer2, owner1, owner2, rider1, rider2, admin])
    db.flush()

    # The three seeded authentication questions, answered by every test
    # account so the recovery flow can be exercised (handout §5).
    from api.core.seed_values import AUTH_QUESTION_NUMBERS
    from api.db.models import PasswordHistory, SecurityAnswer

    for account in (customer, customer2, owner1, owner2, rider1, rider2, admin):
        for number, answer in zip(AUTH_QUESTION_NUMBERS, ("Rizal Street", "Sinigang", "Maria Santos")):
            db.add(
                SecurityAnswer(
                    user_id=account.id,
                    question_number=number,
                    answer_hash=hash_password(answer.lower()),
                )
            )
        # The current password is in the history, so "reuse" can be tested.
        db.add(PasswordHistory(user_id=account.id, password_hash=account.password_hash))
    db.flush()

    db.add_all(
        [
            Rider(user_id=rider1.id, vehicle="Motorcycle", is_available=True),
            Rider(user_id=rider2.id, vehicle="Bike", is_available=True),
        ]
    )

    bowls = Category(name="bowls", icon="🥗", sort_order=1, is_active=True)
    pizza = Category(name="pizza", icon="🍕", sort_order=2, is_active=True)
    db.add_all([bowls, pizza])
    db.flush()

    poblacion = Barangay(name="Poblacion 1", delivery_fee=30, is_deliverable=True)
    compostela = Barangay(name="Compostela", delivery_fee=50, is_deliverable=False)
    db.add_all([poblacion, compostela])

    r1 = Restaurant(
        owner_user_id=owner1.id,
        name="Bowl House",
        category_id=bowls.id,
        cuisine="Healthy",
        tags="Bowls",
        delivery_fee=25,
        delivery_time_min=20,
        delivery_time_max=30,
        is_featured=True,
        is_active=True,
        is_open=True,
    )
    r2 = Restaurant(
        owner_user_id=owner2.id,
        name="Pizza Place",
        category_id=pizza.id,
        cuisine="Italian",
        tags="Pizza",
        delivery_fee=40,
        delivery_time_min=25,
        delivery_time_max=40,
        is_active=True,
        is_open=True,
    )
    r3 = Restaurant(
        owner_user_id=None,
        name="Closed Kitchen",
        category_id=bowls.id,
        cuisine="Filipino",
        delivery_fee=10,
        is_active=True,
        is_open=False,
    )
    db.add_all([r1, r2, r3])
    db.flush()

    m1 = MenuItem(restaurant_id=r1.id, name="Chicken Bowl", price=100, is_available=True)
    m2 = MenuItem(restaurant_id=r1.id, name="Hidden Bowl", price=50, is_available=False)
    m3 = MenuItem(restaurant_id=r2.id, name="Margherita", price=200, is_available=True)
    m4 = MenuItem(restaurant_id=r3.id, name="Closed Dish", price=80, is_available=True)
    db.add_all([m1, m2, m3, m4])

    db.add_all(
        [
            AppSetting(key="delivery_mode", value="flat"),
            AppSetting(key="service_fee", value="45.00"),
            PromoCode(
                code="TEST10",
                discount_type="percent",
                discount_value=10,
                min_order=100,
                is_active=True,
                description="10% off",
            ),
        ]
    )
    db.commit()

    return {
        "customer": customer.id,
        "customer2": customer2.id,
        "owner1": owner1.id,
        "owner2": owner2.id,
        "rider1": rider1.id,
        "rider2": rider2.id,
        "admin": admin.id,
        "r1": r1.id,
        "r2": r2.id,
        "r3": r3.id,
        "m1": m1.id,
        "m2": m2.id,
        "m3": m3.id,
        "m4": m4.id,
    }
