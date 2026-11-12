"""IT 107 system fields are wired to the delivery (not just collected).

The handout asks for four system-defined fields:

    Contact Number | Cuisine Preference | Allergies / Restrictions
    | Delivery Landmark

These tests prove the fields actually reach the people who need them, and
that the confidential ones stay confidential:

  * the kitchen sees the customer's allergies (food safety),
  * the rider who carries the bag sees the landmark and a callable number,
  * everybody else sees the contact number masked or not at all,
  * the order keeps a snapshot, so editing the profile later cannot rewrite
    what the kitchen was told.
"""
from __future__ import annotations

from api.core.encryption import blind_index, encrypt_field
from api.db.models import User
from tests.helpers import (
    API,
    add_to_cart,
    auth,
    idem_headers,
    make_address,
    place_order,
    set_status,
)

ALLERGIES = "Shellfish, Peanuts"
CUISINE = "Filipino"
LANDMARK = "near 7-Eleven"


def _give_customer_system_fields(db, customer_id: int) -> None:
    """Give the seeded customer the four system fields, the way a real
    registration would (phone encrypted at rest)."""
    customer = db.get(User, customer_id)
    customer.allergies = ALLERGIES
    customer.cuisine_preference = CUISINE
    customer.delivery_landmark = LANDMARK
    customer.phone = "09171234567"
    customer.phone_ciphertext = encrypt_field("09171234567")
    customer.phone_index = blind_index("09171234567")
    db.commit()


def _context(payload: dict) -> dict:
    assert "customer_context" in payload, payload.keys()
    return payload["customer_context"]


def test_order_snapshots_the_system_fields(client, db, seed):
    """Checkout freezes the fields onto the order."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")

    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    assert placed.status_code == 201, placed.text

    order = placed.json()["order"]
    ctx = _context(order)
    assert ctx["allergies"] == ALLERGIES
    assert ctx["cuisine_preference"] == CUISINE
    assert ctx["delivery_landmark"] == LANDMARK


def test_address_landmark_overrides_the_profile_one(client, db, seed):
    """A landmark saved with the address is the one that rides along."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")

    response = client.post(
        f"{API}/addresses",
        headers=headers,
        json={
            "label": "Home",
            "street": "123 Main St",
            "barangay": "Poblacion 1",
            "landmark": "beside the church",
            "is_default": True,
        },
    )
    assert response.status_code == 201, response.text
    address_id = response.json()["address"]["id"]

    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    assert placed.status_code == 201, placed.text

    ctx = _context(placed.json()["order"])
    assert ctx["delivery_landmark"] == "beside the church"


def test_snapshot_survives_a_profile_change(client, db, seed):
    """Editing the profile later must not rewrite what the kitchen was told."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")

    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    customer = db.get(User, seed["customer"])
    customer.allergies = "None"
    db.commit()

    owner_headers = auth(client, "owner1@test.ph")
    board = client.get(f"{API}/orders", headers=owner_headers)
    assert board.status_code == 200, board.text
    order = next(o for o in board.json()["items"] if o["id"] == order_id)
    assert _context(order)["allergies"] == ALLERGIES


def test_kitchen_sees_allergies_but_never_the_phone_number(client, db, seed):
    """Food safety yes, contact details no."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    owner_headers = auth(client, "owner1@test.ph")
    board = client.get(f"{API}/orders", headers=owner_headers)
    order = next(o for o in board.json()["items"] if o["id"] == order_id)
    ctx = _context(order)

    assert ctx["allergies"] == ALLERGIES
    assert ctx["cuisine_preference"] == CUISINE
    # The landmark is for the rider, not the kitchen.
    assert ctx["delivery_landmark"] is None
    # The phone number is masked, and the rider flag is off.
    assert ctx["contact_masked"] is True
    assert "09171234567" != ctx["contact_number"]
    assert ctx["contact_number"] and ctx["contact_number"] != "09171234567"
    assert ctx["can_call_customer"] is False


def test_unassigned_rider_gets_nothing_sensitive(client, db, seed):
    """The pickup board must not leak the customer's details."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    owner_headers = auth(client, "owner1@test.ph")
    assert set_status(client, owner_headers, order_id, "accepted").status_code == 200
    assert set_status(client, owner_headers, order_id, "preparing").status_code == 200
    assert (
        set_status(client, owner_headers, order_id, "ready_for_pickup").status_code
        == 200
    )

    rider_headers = auth(client, "rider1@test.ph")
    board = client.get(f"{API}/riders/available", headers=rider_headers)
    assert board.status_code == 200, board.text
    order = next(o for o in board.json()["items"] if o["id"] == order_id)
    ctx = _context(order)

    assert ctx["allergies"] is None
    assert ctx["delivery_landmark"] is None
    assert ctx["can_call_customer"] is False
    assert ctx["contact_number"] != "09171234567"


def test_assigned_rider_gets_the_landmark_and_the_real_number(client, db, seed):
    """The rider who carries the bag can call and can find the house."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    owner_headers = auth(client, "owner1@test.ph")
    for step in ("accepted", "preparing", "ready_for_pickup"):
        assert set_status(client, owner_headers, order_id, step).status_code == 200

    rider_headers = auth(client, "rider1@test.ph")
    claimed = client.post(
        f"{API}/riders/claim", headers=rider_headers, json={"order_id": order_id}
    )
    assert claimed.status_code == 200, claimed.text

    deliveries = client.get(f"{API}/riders/deliveries", headers=rider_headers)
    assert deliveries.status_code == 200, deliveries.text
    order = next(o for o in deliveries.json()["items"] if o["id"] == order_id)
    ctx = _context(order)

    assert ctx["delivery_landmark"] == LANDMARK
    assert ctx["allergies"] == ALLERGIES
    assert ctx["contact_number"] == "09171234567"
    assert ctx["contact_masked"] is False
    assert ctx["can_call_customer"] is True


def test_another_rider_never_gets_the_number(client, db, seed):
    """A rider who did not claim it gets nothing."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    owner_headers = auth(client, "owner1@test.ph")
    for step in ("accepted", "preparing", "ready_for_pickup"):
        assert set_status(client, owner_headers, order_id, step).status_code == 200

    rider_headers = auth(client, "rider1@test.ph")
    client.post(
        f"{API}/riders/claim", headers=rider_headers, json={"order_id": order_id}
    )

    other = auth(client, "rider2@test.ph")
    board = client.get(f"{API}/riders/available", headers=other)
    assert board.status_code == 200
    # The order is not on the other rider's board at all.
    assert all(o["id"] != order_id for o in board.json()["items"])

    own_board = client.get(f"{API}/orders", headers=other)
    assert own_board.status_code == 200
    # Nor on their order list - it is not theirs.
    assert all(o["id"] != order_id for o in own_board.json()["items"])


def test_admin_sees_the_fields_but_the_number_stays_masked(client, db, seed):
    """Oversight without exposing the customer's phone."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    admin_headers = auth(client, "admin@test.ph")
    board = client.get(f"{API}/admin/orders", headers=admin_headers)
    assert board.status_code == 200, board.text
    order = next(o for o in board.json()["items"] if o["id"] == order_id)
    ctx = _context(order)

    assert ctx["allergies"] == ALLERGIES
    assert ctx["delivery_landmark"] == LANDMARK
    assert ctx["contact_masked"] is True
    assert ctx["contact_number"] != "09171234567"
    assert ctx["can_call_customer"] is False


def test_customer_sees_their_own_details(client, db, seed):
    """The customer always sees their own record."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text
    placed = place_order(client, headers, address_id)
    order_id = placed.json()["order"]["id"]

    detail = client.get(f"{API}/orders/{order_id}", headers=headers)
    assert detail.status_code == 200, detail.text
    ctx = _context(detail.json()["order"])

    assert ctx["allergies"] == ALLERGIES
    assert ctx["cuisine_preference"] == CUISINE
    assert ctx["delivery_landmark"] == LANDMARK
    assert ctx["contact_number"] == "09171234567"

    me = client.get(f"{API}/users/me", headers=headers)
    assert me.status_code == 200
    profile = me.json()["user"]
    assert profile["allergies"] == ALLERGIES
    assert profile["cuisine_preference"] == CUISINE
    assert profile["delivery_landmark"] == LANDMARK


def test_address_landmark_is_validated(client, db, seed):
    """The landmark follows the same rules as the registration field."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")

    bad = client.post(
        f"{API}/addresses",
        headers=headers,
        json={
            "label": "Home",
            "street": "123 Main St",
            "barangay": "Poblacion 1",
            "landmark": "x",
            "is_default": True,
        },
    )
    assert bad.status_code == 400, bad.text


def test_idempotent_replay_keeps_the_snapshot(client, db, seed):
    """Replaying a checkout must not re-snapshot the fields."""
    _give_customer_system_fields(db, seed["customer"])
    headers = auth(client, "customer@test.ph")
    address_id = make_address(client, headers)
    added = add_to_cart(client, headers, seed["m1"])
    assert added.status_code == 201, added.text

    first = place_order(client, headers, address_id, key="same-key")
    assert first.status_code == 201, first.text

    customer = db.get(User, seed["customer"])
    customer.allergies = "Changed"
    db.commit()

    replay = place_order(client, headers, address_id, key="same-key")
    assert replay.status_code == 200, replay.text
    assert replay.json()["replayed"] is True
    assert _context(replay.json()["order"])["allergies"] == ALLERGIES
