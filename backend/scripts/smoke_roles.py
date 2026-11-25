"""Role-by-role live check against the REAL database (Postgres).

Runs the app in-process (TestClient) so the CAPTCHA store is reachable -
exactly like the running server - but against the live `cabago_v2`
database with the seeded demo data.

    python scripts/smoke_roles.py

Walks the whole story:
    customer  logs in, fills the basket, places an order
    owner     sees the order, accepts it, marks it preparing
    rider     sees the pickup, claims it, picks it up, delivers it
    customer  tracks the delivered order and leaves a review
    admin     reads the stats, the users and the security dashboard
"""
from __future__ import annotations

import sys
import uuid
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi.testclient import TestClient  # noqa: E402

from api.main import create_app  # noqa: E402
from api.services.captcha_service import captcha_store  # noqa: E402

ACCOUNTS = {
    "customer": ("customer01", "Customer123"),
    "owner": ("owner01", "Owner12345"),
    "rider": ("rider01", "Rider12345"),
    "admin": ("admin01", "Admin12345"),
}

failures: list[str] = []


def check(label: str, ok: bool, extra: str = "") -> None:
    mark = "OK  " if ok else "FAIL"
    print(f"  [{mark}] {label}{(' - ' + extra) if extra else ''}")
    if not ok:
        failures.append(label)


def login(client: TestClient, username: str, password: str) -> dict | None:
    """Log in, whichever way the role's flow works.

    The customer and restaurant roles finish with the emailed code;
    admin and rider get their tokens straight from the password step.
    """
    captcha_id, answer, _png = captcha_store.issue()
    step_one = client.post(
        "/api/v1/auth/login",
        json={
            "username": username,
            "password": password,
            "captcha": answer,
            "captcha_id": captcha_id,
        },
    )
    if step_one.status_code != 200:
        print(f"  [FAIL] {username} log-in step 1 -> {step_one.status_code} "
              f"{step_one.text[:120]}")
        failures.append(f"{username} login")
        return None

    body = step_one.json()
    if "tokens" in body:              # role skips the OTP (admin, rider)
        token = body["tokens"]["access_token"]
        return {"Authorization": f"Bearer {token}"}

    code = body.get("dev_code")
    step_two = client.post(
        "/api/v1/auth/login/verify",
        json={"username": username, "code": code},
    )
    if step_two.status_code != 200:
        print(f"  [FAIL] {username} log-in step 2 -> {step_two.status_code} "
              f"{step_two.text[:120]}")
        failures.append(f"{username} otp")
        return None
    token = step_two.json()["tokens"]["access_token"]
    return {"Authorization": f"Bearer {token}"}


def main() -> int:
    app = create_app()
    with TestClient(app) as client:
        print("\n== 1. log in every role ==")
        headers = {}
        for role, (username, password) in ACCOUNTS.items():
            result = login(client, username, password)
            check(f"{role} signs in", result is not None)
            if result:
                headers[role] = result

        if failures:
            print("\nCannot continue - fix the log-in first.")
            return 1

        print("\n== 2. customer: browse, fill the basket, order ==")
        catalog = client.get("/api/v1/restaurants?page=1&per_page=5")
        check("restaurant list loads", catalog.status_code == 200)
        restaurants = catalog.json()["items"]
        check("there is something to order", bool(restaurants))
        if not restaurants:
            return 1

        first = restaurants[0]
        menu = client.get(f"/api/v1/restaurants/{first['id']}/menu-items")
        check("menu loads", menu.status_code == 200)
        dishes = menu.json()["items"]
        check("the menu has a dish", bool(dishes))

        me = client.get("/api/v1/users/me", headers=headers["customer"])
        check("customer profile loads", me.status_code == 200)
        addresses = me.json().get("addresses") or []
        check("the customer has a delivery address", bool(addresses))
        if not addresses or not dishes:
            return 1

        added = client.post(
            "/api/v1/cart/items",
            headers=headers["customer"],
            json={"menu_item_id": dishes[0]["id"], "quantity": 1},
        )
        check("dish added to the basket", added.status_code == 201,
              f"{added.status_code}")

        placed = client.post(
            "/api/v1/orders",
            headers={
                **headers["customer"],
                # A fresh key per run, so this really places a new order.
                # (Replaying the same key returns the original order -
                # that is the idempotency guarantee working.)
                "Idempotency-Key": f"smoke-{uuid.uuid4().hex[:12]}",
            },
            json={
                "address_id": addresses[0]["id"],
                "payment_method": "cod",
            },
        )
        check("order placed", placed.status_code in (200, 201),
              f"status={placed.status_code} {placed.text[:160]}")
        if placed.status_code != 201:
            return 1
        order = placed.json()["order"]
        order_id = order["id"]
        print(f"       order #{order_id} for {order.get('restaurant', {}).get('name')}")

        print("\n== 3. owner: sees and accepts the order ==")
        owner_orders = client.get("/api/v1/orders", headers=headers["owner"])
        check("owner order board loads", owner_orders.status_code == 200)
        mine = [o for o in owner_orders.json()["items"] if o["id"] == order_id]
        check("the new order is on the owner's board", bool(mine))

        accepted = client.patch(
            f"/api/v1/orders/{order_id}/status",
            headers=headers["owner"],
            json={"status": "accepted"},
        )
        check("owner accepts the order", accepted.status_code == 200,
              accepted.text[:120])

        preparing = client.patch(
            f"/api/v1/orders/{order_id}/status",
            headers=headers["owner"],
            json={"status": "preparing"},
        )
        check("owner marks it preparing", preparing.status_code == 200)

        ready = client.patch(
            f"/api/v1/orders/{order_id}/status",
            headers=headers["owner"],
            json={"status": "ready_for_pickup"},
        )
        check("owner marks it ready for pickup", ready.status_code == 200)

        print("\n== 4. rider: sees, claims, picks up, delivers ==")
        rider_available = client.get("/api/v1/riders/available",
                                     headers=headers["rider"])
        check("rider pickup board loads", rider_available.status_code == 200)
        pickup = [o for o in rider_available.json()["items"] if o["id"] == order_id]
        check("the ready order is on the pickup board", bool(pickup))

        claimed = client.post(
            "/api/v1/riders/claim",
            headers=headers["rider"],
            json={"order_id": order_id},
        )
        check("rider claims the delivery", claimed.status_code == 200,
              claimed.text[:120])

        deliveries = client.get("/api/v1/riders/deliveries",
                                headers=headers["rider"])
        check("rider delivery list loads", deliveries.status_code == 200)
        mine = [
            d for d in deliveries.json()["items"]
            if d.get("id") == order_id
        ]
        check("the claimed delivery is on the rider's list", bool(mine))
        delivery_id = mine[0]["delivery_id"] if mine else 0

        picked = client.patch(
            f"/api/v1/riders/deliveries/{delivery_id}",
            headers=headers["rider"],
            json={"status": "picked_up"},
        )
        check("rider picks it up", picked.status_code == 200, picked.text[:120])

        delivered = client.patch(
            f"/api/v1/riders/deliveries/{delivery_id}",
            headers=headers["rider"],
            json={"status": "delivered"},
        )
        check("rider delivers it", delivered.status_code == 200,
              delivered.text[:120])

        print("\n== 5. customer: tracks it and reviews ==")
        tracked = client.get(f"/api/v1/orders/{order_id}", headers=headers["customer"])
        check("customer can track the order", tracked.status_code == 200)
        check("the order is delivered",
              tracked.json()["order"]["status"] == "delivered",
              tracked.json()["order"]["status"])

        timeline = client.get(f"/api/v1/orders/{order_id}/timeline",
                              headers=headers["customer"])
        check("the timeline loads", timeline.status_code == 200)
        check("the timeline has entries",
              bool(timeline.json().get("timeline")))

        review = client.post(
            f"/api/v1/orders/{order_id}/review",
            headers=headers["customer"],
            json={"rating": 5, "comment": "Smoke test - great food!"},
        )
        check("customer leaves a review", review.status_code in (200, 201),
              review.text[:120])

        print("\n== 6. admin: stats, users, security dashboard ==")
        stats = client.get("/api/v1/admin/stats", headers=headers["admin"])
        check("admin stats load", stats.status_code == 200)
        check("the order is counted", stats.json()["orders"] >= 1)

        users = client.get("/api/v1/admin/users?page=1&per_page=10",
                           headers=headers["admin"])
        check("admin user list loads", users.status_code == 200)

        dashboard = client.get("/api/v1/admin/security/dashboard",
                               headers=headers["admin"])
        check("security dashboard loads", dashboard.status_code == 200)
        check("the dashboard has summary cards",
              bool(dashboard.json().get("summary")))

        activity = client.get("/api/v1/admin/security/activity?page=1&per_page=5",
                              headers=headers["admin"])
        check("security activity loads", activity.status_code == 200)
        check("the log-in was recorded",
              any(row["event_type"] == "LOGIN_SUCCESS"
                  for row in activity.json()["items"]))

        print("\n== 7. role fences ==")
        forbidden = client.get("/api/v1/admin/stats", headers=headers["customer"])
        check("a customer cannot open the admin console",
              forbidden.status_code == 403, str(forbidden.status_code))

        print()
        if failures:
            print(f"FAILED: {len(failures)} check(s): {', '.join(failures)}")
            return 1
        print("EVERY ROLE FLOW WORKS")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
