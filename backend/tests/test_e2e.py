"""End-to-end acceptance flow: customer -> restaurant -> rider -> admin.

This is the §13 "full order flow" test: it drives the API exactly like the
Flutter app does, with no direct database shortcuts for the happy path.
"""
from __future__ import annotations

from tests.helpers import API, add_to_cart, auth, make_address, place_order


def test_full_order_lifecycle(client, seed):
    # ---- sign in -------------------------------------------------------
    customer = auth(client, "customer@test.ph")
    owner = auth(client, "owner1@test.ph")
    rider = auth(client, "rider1@test.ph")
    admin = auth(client, "admin@test.ph")

    # ---- customer browses the catalog ---------------------------------
    listing = client.get(f"{API}/restaurants", params={"open": "true"}).json()
    assert listing["total"] == 2  # the closed kitchen is filtered out

    menu = client.get(f"{API}/restaurants/{seed['r1']}/menu-items").json()["items"]
    assert [dish["name"] for dish in menu] == ["Chicken Bowl"]

    address_id = make_address(client, customer, "Poblacion 1")

    # ---- basket + checkout --------------------------------------------
    assert add_to_cart(client, customer, seed["m1"], 2).status_code == 201
    placed = place_order(
        client,
        customer,
        address_id,
        key="e2e-order-1",
        customer_note="Extra rice, please",
    )
    assert placed.status_code == 201, placed.text
    order = placed.json()["order"]
    order_id = order["id"]
    assert order["status"] == "pending"
    assert order["total"] == 270.0
    assert order["customer_note"] == "Extra rice, please"

    # A retry with the same key never duplicates the order.
    retry = place_order(client, customer, address_id, key="e2e-order-1")
    assert retry.status_code == 200
    assert retry.json()["replayed"] is True
    assert retry.json()["order"]["id"] == order_id

    # ---- restaurant accepts and prepares -------------------------------
    kitchen = client.get(f"{API}/orders", headers=owner, params={"status": "pending"})
    assert kitchen.json()["total"] == 1

    for status in ("accepted", "preparing", "ready_for_pickup"):
        response = client.patch(
            f"{API}/orders/{order_id}/status",
            headers=owner,
            json={"status": status},
        )
        assert response.status_code == 200, response.text
        assert response.json()["order"]["status"] == status

    # ---- rider claims and delivers ------------------------------------
    available = client.get(f"{API}/riders/available", headers=rider).json()["items"]
    assert [item["id"] for item in available] == [order_id]

    claimed = client.post(
        f"{API}/riders/claim", headers=rider, json={"order_id": order_id}
    )
    assert claimed.status_code == 200

    deliveries = client.get(f"{API}/riders/deliveries", headers=rider).json()["items"]
    delivery_id = next(item["delivery_id"] for item in deliveries if item["id"] == order_id)

    picked_up = client.patch(
        f"{API}/riders/deliveries/{delivery_id}",
        headers=rider,
        json={"status": "picked_up"},
    )
    assert picked_up.status_code == 200
    assert picked_up.json()["order"]["status"] == "out_for_delivery"

    delivered = client.patch(
        f"{API}/riders/deliveries/{delivery_id}",
        headers=rider,
        json={"status": "delivered"},
    )
    assert delivered.status_code == 200

    # ---- customer confirms the result ---------------------------------
    final = client.get(f"{API}/orders/{order_id}", headers=customer).json()
    assert final["order"]["status"] == "delivered"
    assert final["order"]["payment"]["status"] == "paid"
    assert final["order"]["payment_method"] == "cod"
    assert final["order"]["delivered_at"]
    assert [entry["status"] for entry in final["timeline"]] == [
        "pending",
        "accepted",
        "preparing",
        "ready_for_pickup",
        "out_for_delivery",
        "delivered",
    ]

    # ---- review once ---------------------------------------------------
    review = client.post(
        f"{API}/orders/{order_id}/review",
        headers=customer,
        json={"rating": 5, "comment": "Still warm when it arrived"},
    )
    assert review.status_code == 201
    assert review.json()["review"]["restaurant_id"] == seed["r1"]

    duplicate = client.post(
        f"{API}/orders/{order_id}/review", headers=customer, json={"rating": 3}
    )
    assert duplicate.status_code == 409

    # ---- admin sees everything ----------------------------------------
    stats = client.get(f"{API}/admin/stats", headers=admin).json()
    assert stats["orders"] == 1
    assert stats["open_orders"] == 0
    assert stats["revenue"] == 270.0

    admin_order = client.get(f"{API}/admin/orders", headers=admin).json()
    assert admin_order["total"] == 1
    assert admin_order["items"][0]["status"] == "delivered"

    reviews = client.get(f"{API}/admin/reviews", headers=admin).json()["items"]
    assert len(reviews) == 1
    assert reviews[0]["order_id"] == order_id

    # Rider earnings reflect the completed delivery.
    rider_stats = client.get(f"{API}/riders/stats", headers=rider).json()["stats"]
    assert rider_stats["total_deliveries"] == 1
