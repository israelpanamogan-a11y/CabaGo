"""P2 feature tests: notifications, auto-cancel, reorder, reject reasons,
promo caps, ownerless checkout block, rider payout/remittance, admin
assign-rider/riders/audit, owner stats & reviews."""
from __future__ import annotations

from api.db.base import utcnow
from api.db.models import Order, PromoCode, Restaurant
from api.services import maintenance
from tests.helpers import (
    API,
    add_to_cart,
    auth,
    create_order,
    make_address,
    place_order,
)


# ---- shared flows ----------------------------------------------------

def _deliver(client, seed, rider=None):
    """Place an m1 order as customer1 and drive it to delivered."""
    rider = rider or auth(client, "rider1@test.ph")
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    order = create_order(client, customer, seed["m1"], 2)
    for status in ("accepted", "preparing", "ready_for_pickup"):
        response = client.patch(
            f"{API}/orders/{order['id']}/status", headers=owner,
            json={"status": status},
        )
        assert response.status_code == 200, response.text
    claimed = client.post(
        f"{API}/riders/claim", headers=rider, json={"order_id": order["id"]}
    )
    assert claimed.status_code == 200, claimed.text
    delivery_id = next(
        d["delivery_id"]
        for d in client.get(f"{API}/riders/deliveries", headers=rider).json()["items"]
        if d["id"] == order["id"]
    )
    for status in ("picked_up", "delivered"):
        response = client.patch(
            f"{API}/riders/deliveries/{delivery_id}", headers=rider,
            json={"status": status},
        )
        assert response.status_code == 200, response.text
    return client.get(
        f"{API}/orders/{order['id']}", headers=customer
    ).json()["order"]


# ---- notifications ---------------------------------------------------

def test_owner_notified_of_new_order(client, seed):
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    create_order(client, customer, seed["m1"], 1)

    inbox = client.get(f"{API}/notifications", headers=owner).json()
    assert inbox["unread"] >= 1
    new_order = next(
        n for n in inbox["items"] if n["title"].startswith("New order #")
    )
    assert new_order["title"].startswith(f"New order #{new_order['order_id']}")
    assert "The Good Bowl" not in new_order["body"]  # r1 is Bowl House


def test_customer_status_notifications_and_mark_read(client, seed):
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    order = create_order(client, customer, seed["m1"], 1)

    # 'accepted' lands in the customer's inbox.
    response = client.patch(
        f"{API}/orders/{order['id']}/status", headers=owner,
        json={"status": "accepted"},
    )
    assert response.status_code == 200, response.text

    inbox = client.get(f"{API}/notifications", headers=customer).json()
    assert inbox["unread"] == 1
    assert inbox["items"][0]["title"] == f"Order #{order['id']} accepted"
    notification_id = inbox["items"][0]["id"]

    marked = client.post(
        f"{API}/notifications/{notification_id}/read", headers=customer
    ).json()["notification"]
    assert marked["is_read"] is True
    assert client.get(f"{API}/notifications", headers=customer).json()["unread"] == 0

    # Another customer's inbox stays empty.
    customer2 = auth(client, "customer2@test.ph")
    other = client.get(f"{API}/notifications", headers=customer2).json()
    assert other["items"] == [] and other["unread"] == 0
    assert (
        client.post(f"{API}/notifications/{notification_id}/read", headers=customer2).status_code
        == 404
    )

    all_read = client.post(f"{API}/notifications/read-all", headers=customer).json()
    assert all_read == {"success": True, "marked": 0}


# ---- cancel reasons ---------------------------------------------------

def test_reject_reason_stored_and_notified(client, seed):
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    order = create_order(client, customer, seed["m1"], 1)

    response = client.patch(
        f"{API}/orders/{order['id']}/status", headers=owner,
        json={"status": "cancelled", "note": "Sold out today"},
    )
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["order"]["cancel_reason"] == "Sold out today"
    assert body["timeline"][-1]["note"] == "Sold out today"

    inbox = client.get(f"{API}/notifications", headers=customer).json()
    cancel_note = next(
        n for n in inbox["items"] if n["title"].endswith("cancelled")
    )
    assert cancel_note["body"] == "Sold out today"


def test_customer_cancel_with_reason_body(client, seed):
    customer = auth(client, "customer@test.ph")
    order = create_order(client, customer, seed["m1"], 1)

    response = client.post(
        f"{API}/orders/{order['id']}/cancel", headers=customer,
        json={"reason": "Found the same dish cheaper elsewhere"},
    )
    assert response.status_code == 200, response.text
    assert response.json()["order"]["cancel_reason"] == (
        "Found the same dish cheaper elsewhere"
    )


# ---- auto-cancel maintenance -----------------------------------------

def test_auto_cancel_after_accept_deadline(client, seed, db):
    customer = auth(client, "customer@test.ph")
    order = create_order(client, customer, seed["m1"], 1)

    # Simulate the clock passing the acceptance deadline.
    row = db.get(Order, order["id"])
    row.accept_by = utcnow() - __import__("datetime").timedelta(minutes=1)
    db.commit()

    result = maintenance.maintenance_step(db)
    assert order["id"] in result["auto_cancelled"]

    final = client.get(f"{API}/orders/{order['id']}", headers=customer).json()
    assert final["order"]["status"] == "cancelled"
    assert "Auto-cancelled" in final["order"]["cancel_reason"]
    assert final["order"]["payment"]["status"] == "cancelled"
    assert any(
        n["title"].endswith("cancelled")
        for n in client.get(f"{API}/notifications", headers=customer).json()["items"]
    )


def test_admin_alerted_once_when_food_unclaimed(client, seed, db):
    admin = auth(client, "admin@test.ph")
    owner = auth(client, "owner1@test.ph")
    order = create_order(client, auth(client, "customer@test.ph"), seed["m1"], 1)
    for status in ("accepted", "preparing", "ready_for_pickup"):
        assert client.patch(
            f"{API}/orders/{order['id']}/status", headers=owner,
            json={"status": status},
        ).status_code == 200

    # Push it past the pickup alert window.
    row = db.get(Order, order["id"])
    row.placed_at = utcnow() - __import__("datetime").timedelta(minutes=90)
    db.commit()

    maintenance.maintenance_step(db)
    inbox = client.get(f"{API}/notifications", headers=admin).json()
    alerts = [
        n for n in inbox["items"] if n["title"].endswith("still waiting for a rider")
    ]
    assert len(alerts) == 1
    assert alerts[0]["order_id"] == order["id"]

    # A second run must not duplicate the alert.
    maintenance.maintenance_step(db)
    inbox = client.get(f"{API}/notifications", headers=admin).json()
    assert [
        n for n in inbox["items"] if n["title"].endswith("still waiting for a rider")
    ] == alerts


# ---- ownerless checkout block ----------------------------------------

def test_ownerless_restaurant_cannot_checkout(client, seed, db):
    db.get(Restaurant, seed["r3"]).is_open = True
    db.commit()

    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)
    added = add_to_cart(client, customer, seed["m4"], 1)
    assert added.status_code == 201, added.text

    response = place_order(client, customer, address_id, key="ownerless-1")
    assert response.status_code == 400, response.text
    assert response.json()["error"]["code"] == "RESTAURANT_NO_OWNER"


# ---- reorder ---------------------------------------------------------

def test_reorder_rebuilds_basket(client, seed):
    customer = auth(client, "customer@test.ph")
    delivered = _deliver(client, seed)

    # Basket still holds this customer's leftovers? None — checkout emptied
    # it. Add an unrelated dish to prove reorder replaces the basket.
    assert add_to_cart(client, customer, seed["m3"], 1).status_code == 201

    response = client.post(
        f"{API}/orders/{delivered['id']}/reorder", headers=customer
    )
    assert response.status_code == 200, response.text
    cart = response.json()
    assert cart["reordered_from"] == delivered["id"]
    assert cart["restaurant_id"] == seed["r1"]
    assert cart["added"] == ["Chicken Bowl"]
    assert cart["skipped"] == []
    assert cart["items"][0]["quantity"] == 2
    assert cart["totals"]["subtotal"] == 200.0


def test_reorder_reports_unavailable_dishes(client, seed, db):
    customer = auth(client, "customer@test.ph")
    delivered = _deliver(client, seed)

    # The dish sells out before the reorder.
    from api.db.models import MenuItem

    db.get(MenuItem, seed["m1"]).is_available = False
    db.commit()

    response = client.post(
        f"{API}/orders/{delivered['id']}/reorder", headers=customer
    )
    assert response.status_code == 200, response.text
    cart = response.json()
    assert cart["added"] == []
    assert cart["skipped"] == [
        {"name": "Chicken Bowl", "reason": "Currently unavailable"}
    ]
    assert cart["items"] == []

    # Checkout must refuse an empty rebuilt basket instead of a 500.
    address_id = make_address(client, customer)
    empty = place_order(client, customer, address_id, key="reorder-empty")
    assert empty.status_code == 400
    assert empty.json()["error"]["code"] == "CART_EMPTY"


def test_reorder_rejected_for_closed_restaurant(client, seed, db):
    customer = auth(client, "customer@test.ph")
    delivered = _deliver(client, seed)
    db.get(Restaurant, seed["r1"]).is_open = False
    db.commit()

    response = client.post(
        f"{API}/orders/{delivered['id']}/reorder", headers=customer
    )
    assert response.status_code == 400, response.text
    assert response.json()["error"]["code"] == "RESTAURANT_CLOSED"


def test_reorder_requires_ownership(client, seed):
    _deliver(client, seed)
    stranger = auth(client, "customer2@test.ph")
    # customer2 has no orders — any id is a 404 for them.
    assert (
        client.post(f"{API}/orders/99999/reorder", headers=stranger).status_code
        == 404
    )


# ---- promo caps ------------------------------------------------------

def test_promo_usage_count_and_max_uses(client, seed, db):
    admin = auth(client, "admin@test.ph")

    created = client.post(
        f"{API}/admin/promos", headers=admin,
        json={
            "code": "once1", "discount_type": "fixed", "discount_value": 50,
            "min_order": 0, "max_uses": 1,
        },
    )
    assert created.status_code == 201, created.text

    customer_headers = auth(client, "customer@test.ph")
    assert add_to_cart(client, customer_headers, seed["m1"], 2).status_code == 201
    address_id = make_address(client, customer_headers)
    first = place_order(
        client, customer_headers, address_id, key="promo-use-1", promo_code="ONCE1"
    )
    assert first.status_code == 201, first.text
    assert first.json()["order"]["discount"] == 50.0

    promo = db.get(PromoCode, "ONCE1")
    assert promo.times_used == 1

    second = client.post(
        f"{API}/cart/items", headers=customer_headers,
        json={"menu_item_id": seed["m1"], "quantity": 1},
    )
    assert second.status_code == 201, second.text
    second = place_order(
        client, customer_headers, address_id, key="promo-use-2", promo_code="ONCE1"
    )
    assert second.status_code == 400, second.text
    assert second.json()["error"]["code"] == "PROMO_EXHAUSTED"


def test_expired_promo_rejected(client, seed):
    admin = auth(client, "admin@test.ph")

    created = client.post(
        f"{API}/admin/promos", headers=admin,
        json={
            "code": "oldday", "discount_type": "percent", "discount_value": 10,
            "expires_at": "2020-01-01T00:00:00",
        },
    )
    assert created.status_code == 201, created.text

    customer = auth(client, "customer@test.ph")
    assert add_to_cart(client, customer, seed["m1"], 1).status_code == 201
    address_id = make_address(client, customer)
    response = place_order(
        client, customer, address_id, key="promo-old", promo_code="OLDDAY"
    )
    assert response.status_code == 400, response.text
    assert response.json()["error"]["code"] == "PROMO_EXPIRED"


# ---- rider availability, payout, remittance ---------------------------

def test_offline_rider_sees_no_board_and_cannot_claim(client, seed):
    owner = auth(client, "owner1@test.ph")
    customer = auth(client, "customer@test.ph")
    rider = auth(client, "rider1@test.ph")
    order = create_order(client, customer, seed["m1"], 1)
    for status in ("accepted", "preparing", "ready_for_pickup"):
        assert client.patch(
            f"{API}/orders/{order['id']}/status", headers=owner,
            json={"status": status},
        ).status_code == 200

    assert client.patch(
        f"{API}/riders/me", headers=rider, json={"is_available": False}
    ).status_code == 200

    assert client.get(f"{API}/riders/available", headers=rider).json() == {"items": []}

    claim = client.post(
        f"{API}/riders/claim", headers=rider, json={"order_id": order["id"]}
    )
    assert claim.status_code == 403, claim.text
    assert claim.json()["error"]["code"] == "RIDER_OFFLINE"


def test_payout_setting_and_cash_remittance(client, seed):
    admin = auth(client, "admin@test.ph")
    rider = auth(client, "rider1@test.ph")

    settings = client.patch(
        f"{API}/admin/settings", headers=admin,
        json={"delivery_mode": "flat", "service_fee": 45, "rider_payout": 55},
    )
    assert settings.status_code == 200, settings.text
    assert settings.json()["rider_payout"] == 55.0
    assert settings.json()["order_accept_timeout_min"] == 15
    assert settings.json()["order_pickup_timeout_min"] == 30

    delivered = _deliver(client, seed, rider=rider)

    stats = client.get(f"{API}/riders/stats", headers=rider).json()["stats"]
    assert stats["total_deliveries"] == 1
    assert stats["earnings"] == 55.0
    assert delivered["total"] == 270.0
    assert stats["cash_collected"] == 270.0
    assert stats["cash_remitted"] == 0.0
    assert stats["cash_to_remit"] == 270.0

    remit = client.post(
        f"{API}/riders/me/remit", headers=rider, json={"amount": 100}
    )
    assert remit.status_code == 200, remit.text
    assert remit.json()["stats"]["cash_remitted"] == 100.0
    assert remit.json()["stats"]["cash_to_remit"] == 170.0

    too_much = client.post(
        f"{API}/riders/me/remit", headers=rider, json={"amount": 999999}
    )
    assert too_much.status_code == 400, too_much.text
    assert too_much.json()["error"]["code"] == "REMIT_TOO_MUCH"


# ---- admin: assign-rider, riders board, audit log ----------------------

def test_admin_assign_rider(client, seed):
    admin = auth(client, "admin@test.ph")
    owner = auth(client, "owner1@test.ph")
    rider = auth(client, "rider1@test.ph")
    customer = auth(client, "customer@test.ph")
    order = create_order(client, customer, seed["m1"], 1)

    # Pre-pickup orders can't take a rider.
    too_early = client.post(
        f"{API}/admin/orders/{order['id']}/assign-rider", headers=admin,
        json={"rider_id": 1},
    )
    assert too_early.status_code == 400, too_early.text

    for status in ("accepted", "preparing", "ready_for_pickup"):
        assert client.patch(
            f"{API}/orders/{order['id']}/status", headers=owner,
            json={"status": status},
        ).status_code == 200

    board = client.get(f"{API}/admin/riders", headers=admin).json()["items"]
    rider_id = next(
        item["rider_id"] for item in board if item["user_id"] == seed["rider1"]
    )

    assigned = client.post(
        f"{API}/admin/orders/{order['id']}/assign-rider", headers=admin,
        json={"rider_id": rider_id},
    )
    assert assigned.status_code == 200, assigned.text
    rider_view = ordered = assigned.json()["order"]
    assert ordered["delivery"]["rider_id"] == rider_id
    assert ordered["delivery"]["rider_name"] == "Riley Rider"

    # The rider and admin audit trail reflect the dispatch.
    deliveries = client.get(f"{API}/riders/deliveries", headers=rider).json()["items"]
    assert deliveries and deliveries[0]["id"] == order["id"]

    again = client.post(
        f"{API}/admin/orders/{order['id']}/assign-rider", headers=admin,
        json={"rider_id": rider_id},
    )
    assert again.status_code == 409, again.text


def test_admin_audit_log_listing(client, seed):
    admin = auth(client, "admin@test.ph")
    logs = client.get(f"{API}/admin/audit-logs", headers=admin).json()
    assert "items" in logs and "total" in logs
    for entry in logs["items"]:
        assert {"id", "action", "created_at"} <= set(entry)


# ---- owner dashboard ---------------------------------------------------

def test_owner_stats_and_reviews(client, seed):
    owner = auth(client, "owner1@test.ph")
    delivered = _deliver(client, seed)

    stats = client.get(f"{API}/restaurants/me/stats", headers=owner).json()
    assert stats["restaurant_id"] == seed["r1"]
    assert stats["delivered"] == 1
    assert stats["revenue"] == 270.0
    assert stats["menu_items"] == 2
    assert stats["unavailable_items"] == 1
    assert stats["cancelled"] == 0
    # The overview's weekly chart and menu-health card.
    assert stats["open_orders"] == 0
    assert len(stats["week"]) == 7
    assert sum(stats["week"]) == 1
    assert stats["missing_photos"] == 2  # neither seeded dish has a photo

    review = client.post(
        f"{API}/orders/{delivered['id']}/review",
        headers=auth(client, "customer@test.ph"),
        json={"rating": 4, "comment": "Great bowls"},
    )
    assert review.status_code == 201, review.text

    reviews = client.get(f"{API}/restaurants/me/reviews", headers=owner).json()
    assert reviews["total"] == 1
    entry = reviews["items"][0]
    assert entry["rating"] == 4
    assert entry["customer_name"] == "Casey Customer"
    assert entry["dishes"] == ["Chicken Bowl"]


def test_restaurant_serializer_includes_new_fields(client, seed):
    response = client.get(f"{API}/restaurants/{seed['r1']}")
    restaurant = response.json()["restaurant"]
    assert "opening_hours" in restaurant
    assert restaurant["busy_extra_minutes"] == 0
