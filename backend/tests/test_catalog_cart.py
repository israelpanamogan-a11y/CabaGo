"""Catalog browsing, menu visibility, addresses, and the server-side cart."""
from __future__ import annotations

from api.db.models import PromoCode

from tests.helpers import API, add_to_cart, auth, make_address


# ---------------------------------------------------------------- catalog

def test_public_catalog_endpoints(client, seed):
    listing = client.get(f"{API}/restaurants")
    assert listing.status_code == 200
    assert listing.json()["total"] == 3

    search = client.get(f"{API}/restaurants", params={"q": "pizza"})
    assert [item["name"] for item in search.json()["items"]] == ["Pizza Place"]

    featured = client.get(f"{API}/restaurants/featured")
    assert [item["name"] for item in featured.json()["items"]] == ["Bowl House"]

    categories = client.get(f"{API}/restaurants/categories")
    assert {item["name"] for item in categories.json()["items"]} == {"bowls", "pizza"}

    barangays = client.get(f"{API}/barangays")
    assert {item["name"] for item in barangays.json()["items"]} == {
        "Poblacion 1",
        "Compostela",
    }

    detail = client.get(f"{API}/restaurants/{seed['r1']}")
    assert detail.status_code == 200
    assert detail.json()["restaurant"]["owner_user_id"] == seed["owner1"]

    assert client.get(f"{API}/restaurants/9999").status_code == 404


def test_menu_hides_unavailable_dishes_from_customers(client, seed):
    public = client.get(f"{API}/restaurants/{seed['r1']}/menu-items")
    assert public.status_code == 200
    names = [item["name"] for item in public.json()["items"]]
    assert names == ["Chicken Bowl"]

    owner = auth(client, "owner1@test.ph")
    owner_view = client.get(
        f"{API}/restaurants/{seed['r1']}/menu-items", headers=owner
    )
    names = [item["name"] for item in owner_view.json()["items"]]
    assert set(names) == {"Chicken Bowl", "Hidden Bowl"}


def test_owner_sees_own_storefront_and_menu(client, seed):
    owner = auth(client, "owner1@test.ph")
    response = client.get(f"{API}/restaurants/me", headers=owner)
    assert response.status_code == 200
    restaurant = response.json()["restaurant"]
    assert restaurant["name"] == "Bowl House"
    assert len(restaurant["menu_items"]) == 2

    customer = auth(client, "customer@test.ph")
    assert client.get(f"{API}/restaurants/me", headers=customer).status_code == 404


def test_restaurant_owners_cannot_edit_other_stores(client, seed):
    owner1 = auth(client, "owner1@test.ph")
    owner2 = auth(client, "owner2@test.ph")

    own_edit = client.patch(
        f"{API}/restaurants/{seed['r1']}",
        headers=owner1,
        json={"description": "Fresh bowls", "is_open": False},
    )
    assert own_edit.status_code == 200
    assert own_edit.json()["restaurant"]["is_open"] is False

    foreign_edit = client.patch(
        f"{API}/restaurants/{seed['r1']}",
        headers=owner2,
        json={"description": "Hijacked"},
    )
    assert foreign_edit.status_code == 403

    # Owner cannot create a dish on someone else's menu either.
    foreign_dish = client.post(
        f"{API}/menu-items",
        headers=owner2,
        json={"restaurant_id": seed["r1"], "name": "Intruder", "price": 10},
    )
    assert foreign_dish.status_code == 403

    # Nor patch it.
    foreign_patch = client.patch(
        f"{API}/menu-items/{seed['m1']}", headers=owner2, json={"price": 1}
    )
    assert foreign_patch.status_code == 403


# --------------------------------------------------------------- addresses

def test_address_crud_and_default_flag(client, seed):
    headers = auth(client, "customer@test.ph")

    first = client.post(
        f"{API}/addresses",
        headers=headers,
        json={"label": "Home", "street": "1 Main St", "barangay": "Poblacion 1"},
    )
    assert first.status_code == 201
    assert first.json()["address"]["is_default"] is True

    second = client.post(
        f"{API}/addresses",
        headers=headers,
        json={"label": "Work", "street": "2 Market St", "barangay": "Poblacion 1"},
    )
    assert second.status_code == 201
    second_id = second.json()["address"]["id"]

    defaulted = client.patch(f"{API}/addresses/{second_id}/default", headers=headers)
    assert defaulted.status_code == 200
    assert defaulted.json()["address"]["is_default"] is True

    items = client.get(f"{API}/addresses", headers=headers).json()["items"]
    assert items[0]["id"] == second_id  # default first
    assert sum(1 for item in items if item["is_default"]) == 1

    removed = client.delete(f"{API}/addresses/{second_id}", headers=headers)
    assert removed.status_code == 200
    assert len(client.get(f"{API}/addresses", headers=headers).json()["items"]) == 1


def test_addresses_must_be_inside_cabadbaran(client, seed):
    headers = auth(client, "customer@test.ph")
    outside = client.post(
        f"{API}/addresses",
        headers=headers,
        json={"street": "1 Elsewhere", "barangay": "Compostela"},
    )
    assert outside.status_code == 400
    assert outside.json()["error"]["code"] == "OUTSIDE_DELIVERY_AREA"

    missing = client.post(
        f"{API}/addresses", headers=headers, json={"street": "1 Somewhere"}
    )
    assert missing.status_code == 400
    assert missing.json()["error"]["code"] == "OUTSIDE_DELIVERY_AREA"


def test_addresses_are_private_to_their_owner(client, seed):
    owner = auth(client, "customer@test.ph")
    other = auth(client, "customer2@test.ph")
    address_id = make_address(client, owner)

    assert (
        client.patch(
            f"{API}/addresses/{address_id}", headers=other, json={"street": "Nope"}
        ).status_code
        == 404
    )
    assert (
        client.delete(f"{API}/addresses/{address_id}", headers=other).status_code
        == 404
    )
    assert (
        client.patch(
            f"{API}/addresses/{address_id}/default", headers=other
        ).status_code
        == 404
    )
    items = client.get(f"{API}/addresses", headers=other).json()["items"]
    assert items == []


# -------------------------------------------------------------------- cart

def test_cart_totals_come_from_the_server(client, seed):
    headers = auth(client, "customer@test.ph")

    empty = client.get(f"{API}/cart", headers=headers)
    assert empty.status_code == 200
    assert empty.json()["cart"]["items"] == []
    assert empty.json()["cart"]["restaurant_id"] is None
    assert empty.json()["cart"]["totals"]["subtotal"] == 0.0
    assert empty.json()["cart"]["totals"]["delivery_fee"] == 0.0

    added = add_to_cart(client, headers, seed["m1"], 2)
    assert added.status_code == 201
    cart = added.json()["cart"]
    assert cart["restaurant_name"] == "Bowl House"
    assert cart["item_count"] == 2
    assert cart["totals"] == {
        "subtotal": 200.0,
        "delivery_fee": 25.0,
        "service_fee": 45.0,
        "discount": 0.0,
        "total": 270.0,
    }


def test_cart_rejects_unavailable_dishes_and_bad_quantities(client, seed):
    headers = auth(client, "customer@test.ph")

    unavailable = add_to_cart(client, headers, seed["m2"])
    assert unavailable.status_code == 400
    assert unavailable.json()["error"]["code"] == "ITEM_UNAVAILABLE"

    unknown = add_to_cart(client, headers, 9999)
    assert unknown.status_code == 400

    zero = add_to_cart(client, headers, seed["m1"], 0)
    assert zero.status_code == 400
    assert zero.json()["error"]["code"] == "VALIDATION"

    too_many = add_to_cart(client, headers, seed["m1"], 100)
    assert too_many.status_code == 400
    assert too_many.json()["error"]["code"] == "VALIDATION"


def test_cart_conflict_never_silently_erases_the_basket(client, seed):
    headers = auth(client, "customer@test.ph")
    add_to_cart(client, headers, seed["m1"], 2)

    conflict = add_to_cart(client, headers, seed["m3"], 1)
    assert conflict.status_code == 409
    error = conflict.json()["error"]
    assert error["code"] == "CART_RESTAURANT_CONFLICT"
    assert "Bowl House" in error["message"]
    assert error["errors"]["current_restaurant"] == ["Bowl House"]
    assert error["errors"]["requested_restaurant"] == ["Pizza Place"]

    # The original basket is untouched.
    cart = client.get(f"{API}/cart", headers=headers).json()["cart"]
    assert cart["restaurant_name"] == "Bowl House"
    assert [item["menu_item_id"] for item in cart["items"]] == [seed["m1"]]
    assert cart["item_count"] == 2

    # Explicit consent swaps the basket.
    replaced = add_to_cart(client, headers, seed["m3"], 1, confirm_replace=True)
    assert replaced.status_code == 201
    cart = replaced.json()["cart"]
    assert cart["restaurant_name"] == "Pizza Place"
    assert [item["menu_item_id"] for item in cart["items"]] == [seed["m3"]]


def test_cart_item_update_and_removal(client, seed):
    headers = auth(client, "customer@test.ph")
    cart = add_to_cart(client, headers, seed["m1"], 1).json()["cart"]
    cart_item_id = cart["items"][0]["id"]

    updated = client.patch(
        f"{API}/cart/items/{cart_item_id}", headers=headers, json={"quantity": 3}
    )
    assert updated.status_code == 200
    assert updated.json()["cart"]["totals"]["subtotal"] == 300.0

    removed = client.delete(f"{API}/cart/items/{cart_item_id}", headers=headers)
    assert removed.status_code == 200
    assert removed.json()["cart"]["items"] == []
    assert removed.json()["cart"]["restaurant_id"] is None

    # Someone else's cart item id is invisible.
    other = auth(client, "customer2@test.ph")
    foreign_item = add_to_cart(client, other, seed["m3"], 1).json()["cart"]["items"][0]
    assert (
        client.patch(
            f"{API}/cart/items/{foreign_item['id']}",
            headers=headers,
            json={"quantity": 2},
        ).status_code
        == 404
    )
    assert (
        client.delete(f"{API}/cart/items/{foreign_item['id']}", headers=headers)
    ).status_code == 404


def test_promo_engine_and_clear(client, seed, db):
    headers = auth(client, "customer@test.ph")
    add_to_cart(client, headers, seed["m1"], 1)

    promo = db.get(PromoCode, "TEST10")
    promo.min_order = 150
    db.commit()
    below_min = client.post(
        f"{API}/cart/promo", headers=headers, json={"code": "TEST10"}
    )
    assert below_min.status_code == 400
    assert below_min.json()["error"]["code"] == "PROMO_MIN_ORDER"

    promo.min_order = 100
    db.commit()

    unknown = client.post(
        f"{API}/cart/promo", headers=headers, json={"code": "NOPE"}
    )
    assert unknown.status_code == 400
    assert unknown.json()["error"]["code"] == "PROMO_INVALID"

    applied = client.post(
        f"{API}/cart/promo", headers=headers, json={"code": "test10"}
    )
    assert applied.status_code == 200
    assert applied.json()["promo"]["code"] == "TEST10"
    assert applied.json()["cart"]["totals"]["discount"] == 10.0
    assert applied.json()["cart"]["totals"]["total"] == 160.0

    # Adding another item re-evaluates the percent discount server-side.
    cart = add_to_cart(client, headers, seed["m1"], 1).json()["cart"]
    assert cart["item_count"] == 2
    assert cart["totals"]["discount"] == 20.0
    assert cart["totals"]["total"] == 250.0

    cleared = client.delete(f"{API}/cart", headers=headers)
    assert cleared.status_code == 200
    assert client.get(f"{API}/cart", headers=headers).json()["cart"]["items"] == []

