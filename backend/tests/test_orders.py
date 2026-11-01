"""Checkout, idempotency, lifecycle, ownership, cancellation, reviews, admin."""
from __future__ import annotations

from api.db.models import Address, AuditLog, MenuItem, Order

from tests.helpers import (
    API,
    add_to_cart,
    auth,
    idem_headers,
    make_address,
    place_order,
    set_status,
)


# ---------------------------------------------------------------- helpers

def _ready_order(client, seed):
    """Place an order and walk it to ready_for_pickup; return ids/headers."""
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    address_id = make_address(client, customer)
    assert add_to_cart(client, customer, seed["m1"], 2).status_code == 201
    placed = place_order(client, customer, address_id)
    assert placed.status_code == 201, placed.text
    order_id = placed.json()["order"]["id"]

    for status in ("accepted", "preparing", "ready_for_pickup"):
        response = set_status(client, owner, order_id, status)
        assert response.status_code == 200, response.text
    return order_id, customer, owner


def _deliver_order(client, seed):
    order_id, customer, _ = _ready_order(client, seed)
    rider = auth(client, "rider1@test.ph")
    claimed = client.post(
        f"{API}/riders/claim", headers=rider, json={"order_id": order_id}
    )
    assert claimed.status_code == 200, claimed.text

    deliveries = client.get(f"{API}/riders/deliveries", headers=rider).json()["items"]
    delivery_id = next(d["delivery_id"] for d in deliveries if d["id"] == order_id)
    picked = client.patch(
        f"{API}/riders/deliveries/{delivery_id}",
        headers=rider,
        json={"status": "picked_up"},
    )
    assert picked.status_code == 200, picked.text
    delivered = client.patch(
        f"{API}/riders/deliveries/{delivery_id}",
        headers=rider,
        json={"status": "delivered"},
    )
    assert delivered.status_code == 200, delivered.text
    return order_id, customer, rider


# --------------------------------------------------------------- checkout

def test_checkout_requires_an_idempotency_key(client, seed):
    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)

    response = client.post(
        f"{API}/orders", headers=customer, json={"address_id": address_id}
    )
    assert response.status_code == 400
    assert response.json()["error"]["code"] == "IDEMPOTENCY_KEY_REQUIRED"
    assert client.get(f"{API}/orders", headers=customer).json()["total"] == 0


def test_checkout_server_prices_snapshot_and_timeline(client, seed):
    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 2)

    response = place_order(client, customer, address_id)
    assert response.status_code == 201, response.text
    body = response.json()
    assert body["replayed"] is False

    order = body["order"]
    assert order["status"] == "pending"
    assert order["restaurant"]["name"] == "Bowl House"
    assert order["subtotal"] == 200.0
    assert order["delivery_fee"] == 25.0
    assert order["service_fee"] == 45.0
    assert order["total"] == 270.0
    assert order["payment_method"] == "cod"
    assert order["payment"]["method"] == "cod"
    assert order["payment"]["status"] == "pending"
    assert order["payment"]["amount"] == 270.0
    assert order["placed_at"].endswith("Z")

    item = order["order_items"][0]
    assert item["menu_item_id"] == seed["m1"]
    assert item["name"] == "Chicken Bowl"
    assert item["quantity"] == 2
    assert item["unit_price"] == 100.0

    assert [entry["status"] for entry in body["timeline"]] == ["pending"]

    # Cart is emptied only after a successful checkout.
    cart = client.get(f"{API}/cart", headers=customer).json()["cart"]
    assert cart["items"] == []
    assert cart["restaurant_id"] is None


def test_same_idempotency_key_returns_the_original_order(client, seed):
    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)

    first = place_order(client, customer, address_id, key="checkout-abc")
    assert first.status_code == 201
    order_id = first.json()["order"]["id"]

    second = place_order(client, customer, address_id, key="checkout-abc")
    assert second.status_code == 200
    assert second.json()["replayed"] is True
    assert second.json()["order"]["id"] == order_id

    listing = client.get(f"{API}/orders", headers=customer).json()
    assert listing["total"] == 1


def test_checkout_recalculates_prices_from_the_database(client, seed, db):
    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)

    # A menu edit between adding to the basket and checking out must win.
    item = db.get(MenuItem, seed["m1"])
    item.price = 150
    db.commit()

    # Client-supplied money fields are ignored entirely.
    order = place_order(
        client,
        customer,
        address_id,
        total=1,
        subtotal=1,
        delivery_fee=0,
        service_fee=0,
        discount=999,
    ).json()["order"]
    assert order["subtotal"] == 150.0
    assert order["delivery_fee"] == 25.0
    assert order["service_fee"] == 45.0
    assert order["discount"] == 0.0
    assert order["total"] == 220.0
    assert order["order_items"][0]["unit_price"] == 150.0


def test_order_keeps_item_name_after_menu_rename(client, seed, db):
    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)
    order_id = place_order(client, customer, address_id).json()["order"]["id"]

    item = db.get(MenuItem, seed["m1"])
    item.name = "Renamed Bowl"
    db.commit()

    order = client.get(f"{API}/orders/{order_id}", headers=customer).json()["order"]
    assert order["order_items"][0]["name"] == "Chicken Bowl"


def test_checkout_rejections(client, seed, db):
    customer = auth(client, "customer@test.ph")
    address_id = make_address(client, customer)

    # Empty basket.
    empty = place_order(client, customer, address_id)
    assert empty.status_code == 400
    assert empty.json()["error"]["code"] == "CART_EMPTY"

    # Launch policy: cash on delivery only.
    add_to_cart(client, customer, seed["m1"], 1)
    non_cod = place_order(client, customer, address_id, payment_method="card")
    assert non_cod.status_code == 400
    assert non_cod.json()["error"]["code"] == "PAYMENT_METHOD_UNAVAILABLE"

    # Someone else's address.
    other = auth(client, "customer2@test.ph")
    foreign_address = make_address(client, other)
    foreign = place_order(client, customer, foreign_address)
    assert foreign.status_code == 400
    assert foreign.json()["error"]["code"] == "INVALID_ADDRESS"

    # An address edited to a non-deliverable barangay is still blocked.
    address = db.get(Address, address_id)
    address.barangay = "Compostela"
    db.commit()
    outside = place_order(client, customer, address_id)
    assert outside.status_code == 400
    assert outside.json()["error"]["code"] == "OUTSIDE_DELIVERY_AREA"
    address.barangay = "Poblacion 1"
    db.commit()

    # Closed restaurant.
    clear = client.delete(f"{API}/cart", headers=customer)
    assert clear.status_code == 200
    add_to_cart(client, customer, seed["m4"], 1)
    closed = place_order(client, customer, address_id)
    assert closed.status_code == 400
    assert closed.json()["error"]["code"] == "RESTAURANT_CLOSED"


def test_orders_are_isolated_between_customers(client, seed):
    customer = auth(client, "customer@test.ph")
    other = auth(client, "customer2@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)
    order_id = place_order(client, customer, address_id).json()["order"]["id"]

    assert client.get(f"{API}/orders/{order_id}", headers=other).status_code == 404
    assert (
        client.get(f"{API}/orders/{order_id}/timeline", headers=other).status_code
        == 404
    )
    assert client.post(f"{API}/orders/{order_id}/cancel", headers=other).status_code == 404
    assert client.get(f"{API}/orders", headers=other).json()["total"] == 0


def test_orders_are_isolated_between_restaurants(client, seed):
    customer = auth(client, "customer@test.ph")
    owner1 = auth(client, "owner1@test.ph")
    owner2 = auth(client, "owner2@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)
    order_id = place_order(client, customer, address_id).json()["order"]["id"]

    assert client.get(f"{API}/orders", headers=owner1).json()["total"] == 1
    assert client.get(f"{API}/orders", headers=owner2).json()["total"] == 0
    assert client.get(f"{API}/orders/{order_id}", headers=owner2).status_code == 404
    assert set_status(client, owner2, order_id, "accepted").status_code == 404

    # Even a valid transition is refused for a different restaurant.
    assert set_status(client, owner1, order_id, "accepted").status_code == 200


def test_status_transition_rules(client, seed):
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    admin = auth(client, "admin@test.ph")
    address_id = make_address(client, customer)
    add_to_cart(client, customer, seed["m1"], 1)
    order_id = place_order(client, customer, address_id).json()["order"]["id"]

    # Customers can never move the kitchen flow.
    assert set_status(client, customer, order_id, "accepted").status_code == 403

    # Unknown statuses and skipped steps are rejected.
    unknown = client.patch(
        f"{API}/orders/{order_id}/status", headers=owner, json={"status": "flying"}
    )
    assert unknown.status_code == 400
    assert unknown.json()["error"]["code"] == "VALIDATION"

    skipped = set_status(client, owner, order_id, "ready_for_pickup")
    assert skipped.status_code == 400
    assert skipped.json()["error"]["code"] == "INVALID_TRANSITION"

    assert set_status(client, owner, order_id, "accepted").status_code == 200
    repeated = set_status(client, owner, order_id, "accepted")
    assert repeated.status_code == 400
    assert repeated.json()["error"]["code"] == "INVALID_TRANSITION"

    assert set_status(client, owner, order_id, "preparing").status_code == 200
    assert set_status(client, owner, order_id, "ready_for_pickup").status_code == 200

    # The kitchen cannot mark its own order out for delivery.
    assert set_status(client, owner, order_id, "out_for_delivery").status_code == 403

    # Admins may move an order forward, but not skip lifecycle steps.
    admin_skip = client.patch(
        f"{API}/admin/orders/{order_id}/status",
        headers=admin,
        json={"status": "delivered"},
    )
    assert admin_skip.status_code == 400
    admin_ok = client.patch(
        f"{API}/admin/orders/{order_id}/status",
        headers=admin,
        json={"status": "out_for_delivery"},
    )
    assert admin_ok.status_code == 200
    assert admin_ok.json()["order"]["status"] == "out_for_delivery"

    timeline = client.get(f"{API}/orders/{order_id}/timeline", headers=customer).json()
    assert [entry["status"] for entry in timeline["timeline"]] == [
        "pending",
        "accepted",
        "preparing",
        "ready_for_pickup",
        "out_for_delivery",
    ]


def test_cancellation_rules(client, seed):
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    address_id = make_address(client, customer)

    def new_order():
        add_to_cart(client, customer, seed["m1"], 1)
        return place_order(client, customer, address_id).json()["order"]["id"]

    # Customer may cancel while pending.
    pending_id = new_order()
    cancelled = client.post(f"{API}/orders/{pending_id}/cancel", headers=customer)
    assert cancelled.status_code == 200
    order = cancelled.json()["order"]
    assert order["status"] == "cancelled"
    assert order["payment"]["status"] == "cancelled"
    again = client.post(f"{API}/orders/{pending_id}/cancel", headers=customer)
    assert again.status_code == 400

    # Customer may cancel while accepted.
    accepted_id = new_order()
    assert set_status(client, owner, accepted_id, "accepted").status_code == 200
    assert (
        client.post(f"{API}/orders/{accepted_id}/cancel", headers=customer).status_code
        == 200
    )

    # Once preparing, only the restaurant can cancel.
    preparing_id = new_order()
    assert set_status(client, owner, preparing_id, "accepted").status_code == 200
    assert set_status(client, owner, preparing_id, "preparing").status_code == 200
    blocked = client.post(f"{API}/orders/{preparing_id}/cancel", headers=customer)
    assert blocked.status_code == 403
    assert blocked.json()["error"]["code"] == "CANNOT_CANCEL"
    by_restaurant = client.post(
        f"{API}/orders/{preparing_id}/cancel", headers=owner
    )
    assert by_restaurant.status_code == 200
    assert by_restaurant.json()["order"]["status"] == "cancelled"

    # Ready for pickup: the kitchen can no longer cancel it.
    ready_id = new_order()
    for status in ("accepted", "preparing", "ready_for_pickup"):
        assert set_status(client, owner, ready_id, status).status_code == 200
    assert (
        client.post(f"{API}/orders/{ready_id}/cancel", headers=owner).status_code == 403
    )
    assert (
        client.post(f"{API}/orders/{ready_id}/cancel", headers=customer).status_code
        == 403
    )


def test_rider_claim_and_delivery_isolation(client, seed):
    order_id, customer, owner = _ready_order(client, seed)
    rider1 = auth(client, "rider1@test.ph")
    rider2 = auth(client, "rider2@test.ph")

    available = client.get(f"{API}/riders/available", headers=rider1).json()["items"]
    assert [order["id"] for order in available] == [order_id]

    assert (
        client.post(
            f"{API}/riders/claim", headers=rider2, json={"order_id": order_id}
        ).status_code
        == 200
    )
    second = client.post(
        f"{API}/riders/claim", headers=rider1, json={"order_id": order_id}
    )
    assert second.status_code == 409

    # The second rider cannot see or touch this delivery.
    assert client.get(f"{API}/orders/{order_id}", headers=rider1).status_code == 404
    assert client.get(f"{API}/orders", headers=rider1).json()["total"] == 0
    assert set_status(client, rider1, order_id, "out_for_delivery").status_code == 404

    # Riders cannot cancel; the customer cannot pull it back either.
    assert (
        client.post(f"{API}/orders/{order_id}/cancel", headers=rider2).status_code
        == 403
    )

    # Rider2 walks the delivery to completion.
    deliveries = client.get(f"{API}/riders/deliveries", headers=rider2).json()["items"]
    assert len(deliveries) == 1
    delivery = deliveries[0]
    assert delivery["id"] == order_id
    assert delivery["delivery_status"] == "assigned"

    early_delivery = client.patch(
        f"{API}/riders/deliveries/{delivery['delivery_id']}",
        headers=rider2,
        json={"status": "delivered"},
    )
    assert early_delivery.status_code == 400

    picked = client.patch(
        f"{API}/riders/deliveries/{delivery['delivery_id']}",
        headers=rider2,
        json={"status": "picked_up"},
    )
    assert picked.status_code == 200
    assert picked.json()["order"]["status"] == "out_for_delivery"

    delivered = client.patch(
        f"{API}/riders/deliveries/{delivery['delivery_id']}",
        headers=rider2,
        json={"status": "delivered"},
    )
    assert delivered.status_code == 200
    order = delivered.json()["order"]
    assert order["status"] == "delivered"
    assert order["payment"]["status"] == "paid"
    assert order["delivered_at"]

    # Rider cannot repeat the update, and stats/history reflect it.
    repeated = client.patch(
        f"{API}/riders/deliveries/{delivery['delivery_id']}",
        headers=rider2,
        json={"status": "delivered"},
    )
    assert repeated.status_code == 400
    stats = client.get(f"{API}/riders/stats", headers=rider2).json()["stats"]
    assert stats["total_deliveries"] == 1
    history = client.get(f"{API}/riders/history", headers=rider2).json()["items"]
    assert [entry["order_id"] for entry in history] == [order_id]


def test_reviews_only_for_delivered_orders_once(client, seed):
    order_id, customer, rider = _deliver_order(client, seed)
    other = auth(client, "customer2@test.ph")

    early_order_id, customer_for_early, _ = _ready_order(client, seed)
    not_yet = client.post(
        f"{API}/orders/{early_order_id}/review",
        headers=customer_for_early,
        json={"rating": 5},
    )
    assert not_yet.status_code == 400
    assert not_yet.json()["error"]["code"] == "ORDER_NOT_DELIVERED"

    assert (
        client.post(
            f"{API}/orders/{order_id}/review", headers=other, json={"rating": 5}
        ).status_code
        == 404
    )

    invalid = client.post(
        f"{API}/orders/{order_id}/review", headers=customer, json={"rating": 6}
    )
    assert invalid.status_code == 400
    assert invalid.json()["error"]["code"] == "VALIDATION"

    created = client.post(
        f"{API}/orders/{order_id}/review",
        headers=customer,
        json={"rating": 5, "comment": "Hot and fresh"},
    )
    assert created.status_code == 201
    review = created.json()["review"]
    assert review["rating"] == 5
    assert review["order_id"] == order_id

    duplicate = client.post(
        f"{API}/orders/{order_id}/review", headers=customer, json={"rating": 4}
    )
    assert duplicate.status_code == 409
    assert duplicate.json()["error"]["code"] == "REVIEW_EXISTS"

    restaurant = client.get(f"{API}/restaurants/{seed['r1']}").json()["restaurant"]
    assert restaurant["rating"] == 5.0
    assert restaurant["rating_count"] == 1


def test_admin_endpoints_and_audit_trail(client, seed, db):
    admin = auth(client, "admin@test.ph")
    customer = auth(client, "customer@test.ph")

    assert client.get(f"{API}/admin/stats", headers=customer).status_code == 403

    stats = client.get(f"{API}/admin/stats", headers=admin)
    assert stats.status_code == 200
    body = stats.json()
    assert body["users"] == 7
    assert body["restaurants"] == 3
    assert body["dishes"] == 4
    assert body["orders"] == 0

    users = client.get(f"{API}/admin/users", headers=admin).json()
    assert users["total"] == 7
    filtered = client.get(f"{API}/admin/users", headers=admin, params={"role": "rider"})
    assert filtered.json()["total"] == 2

    self_role = client.patch(
        f"{API}/admin/users/{seed['admin']}/role",
        headers=admin,
        json={"role": "customer"},
    )
    assert self_role.status_code == 400

    changed = client.patch(
        f"{API}/admin/users/{seed['customer2']}/role",
        headers=admin,
        json={"role": "rider"},
    )
    assert changed.status_code == 200
    assert changed.json()["user"]["role"] == "rider"

    log = db.query(AuditLog).filter(AuditLog.action == "user.role_changed").one()
    assert log.actor_user_id == seed["admin"]
    assert log.resource_id == str(seed["customer2"])

    # Owners must be unlinked before deletion.
    blocked = client.delete(f"{API}/admin/users/{seed['owner1']}", headers=admin)
    assert blocked.status_code == 400

    settings = client.get(f"{API}/admin/settings", headers=admin).json()
    assert settings["delivery_mode"] == "flat"
    updated = client.patch(
        f"{API}/admin/settings",
        headers=admin,
        json={"delivery_mode": "per_barangay", "service_fee": 50},
    )
    assert updated.status_code == 200
    assert updated.json()["delivery_mode"] == "per_barangay"
    assert updated.json()["service_fee"] == 50.0

    created = client.post(
        f"{API}/admin/categories",
        headers=admin,
        json={"name": "drinks", "icon": "🥤"},
    )
    assert created.status_code == 201
    assert (
        client.post(
            f"{API}/admin/categories",
            headers=admin,
            json={"name": "drinks", "icon": "🥤"},
        ).status_code
        == 409
    )


def test_admin_can_delete_an_order_and_review(client, seed, db):
    admin = auth(client, "admin@test.ph")
    order_id, customer, _ = _deliver_order(client, seed)
    client.post(
        f"{API}/orders/{order_id}/review", headers=customer, json={"rating": 4}
    )

    reviews = client.get(f"{API}/admin/reviews", headers=admin).json()["items"]
    assert len(reviews) == 1
    assert client.delete(
        f"{API}/admin/reviews/{reviews[0]['id']}", headers=admin
    ).status_code == 200
    restaurant = client.get(f"{API}/restaurants/{seed['r1']}").json()["restaurant"]
    assert restaurant["rating_count"] == 0

    assert client.delete(f"{API}/admin/orders/{order_id}", headers=admin).status_code == 200
    assert db.query(Order).filter(Order.id == order_id).first() is None
    assert db.query(AuditLog).filter(AuditLog.action == "order.deleted").count() == 1
