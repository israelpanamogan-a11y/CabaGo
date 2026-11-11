"""Town profile + barangay coverage endpoints."""

from tests.helpers import API, auth

DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]


def _payload(profile: dict) -> dict:
    return {
        "name": profile["name"],
        "province": profile["province"],
        "country": profile["country"],
        "timezone": profile["timezone"],
        "accepting_orders": profile["accepting_orders"],
        "delivery": profile["delivery"],
        "hours": profile["hours"],
    }


def test_admin_gets_default_town_profile(client, seed):
    admin = auth(client, "admin@test.ph")
    res = client.get(f"{API}/admin/town-profile", headers=admin)
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["town_id"] == "TWN-001"
    assert body["name"] == "Cabadbaran"
    assert body["accepting_orders"] is True
    assert len(body["hours"]) == 7
    assert [h["day"] for h in body["hours"]] == DAYS


def test_admin_updates_and_reads_town_profile(client, seed, db):
    admin = auth(client, "admin@test.ph")
    current = client.get(f"{API}/admin/town-profile", headers=admin).json()
    payload = _payload(current)
    payload["name"] = "Cabadbaran City"
    payload["delivery"]["base_delivery_fee"] = 45.0
    payload["delivery"]["eta_min"] = 25
    payload["delivery"]["eta_max"] = 50
    payload["accepting_orders"] = False
    payload["hours"][0]["open"] = "07:00"
    payload["hours"][0]["close"] = "20:00"
    payload["hours"][6]["enabled"] = False

    res = client.patch(f"{API}/admin/town-profile", headers=admin, json=payload)
    assert res.status_code == 200, res.text
    saved = res.json()["profile"]
    assert saved["name"] == "Cabadbaran City"
    assert saved["delivery"]["base_delivery_fee"] == 45.0
    assert saved["accepting_orders"] is False
    assert saved["hours"][0]["open"] == "07:00"
    assert saved["hours"][6]["enabled"] is False

    fetched = client.get(f"{API}/admin/town-profile", headers=admin).json()
    assert fetched["name"] == "Cabadbaran City"
    assert fetched["delivery"]["eta_max"] == 50

    logs = client.get(f"{API}/admin/audit-logs", headers=admin).json()["items"]
    assert any(log["action"] == "town_profile.updated" for log in logs)


def test_town_profile_validation(client, seed):
    admin = auth(client, "admin@test.ph")
    current = client.get(f"{API}/admin/town-profile", headers=admin).json()
    payload = _payload(current)

    bad_eta = _payload(current)
    bad_eta["delivery"]["eta_min"] = 60
    bad_eta["delivery"]["eta_max"] = 30
    assert (
        client.patch(f"{API}/admin/town-profile", headers=admin, json=bad_eta).status_code
        == 400
    )

    bad_hours = _payload(current)
    bad_hours["hours"][0]["open"] = "25:00"
    assert (
        client.patch(f"{API}/admin/town-profile", headers=admin, json=bad_hours).status_code
        == 400
    )

    missing_day = _payload(current)
    missing_day["hours"] = missing_day["hours"][:6]
    assert (
        client.patch(f"{API}/admin/town-profile", headers=admin, json=missing_day).status_code
        == 400
    )


def test_barangay_coverage_toggle_and_fee(client, seed):
    admin = auth(client, "admin@test.ph")
    barangays = client.get(f"{API}/admin/barangays", headers=admin).json()["items"]
    poblacion = next(b for b in barangays if b["name"] == "Poblacion 1")
    assert poblacion["is_deliverable"] is True

    toggled = client.patch(
        f"{API}/admin/barangays/{poblacion['id']}/coverage",
        headers=admin,
        json={"is_deliverable": False, "delivery_fee": 60},
    )
    assert toggled.status_code == 200, toggled.text
    assert toggled.json()["barangay"]["is_deliverable"] is False
    assert toggled.json()["barangay"]["delivery_fee"] == 60.0

    logs = client.get(f"{API}/admin/audit-logs", headers=admin).json()["items"]
    assert any(log["action"] == "barangay.coverage_updated" for log in logs)

    empty = client.patch(
        f"{API}/admin/barangays/{poblacion['id']}/coverage",
        headers=admin,
        json={},
    )
    assert empty.status_code == 400

    missing = client.patch(
        f"{API}/admin/barangays/99999/coverage",
        headers=admin,
        json={"is_deliverable": True},
    )
    assert missing.status_code == 404


def test_town_endpoints_are_admin_only(client, seed):
    customer = auth(client, "customer@test.ph")
    assert client.get(f"{API}/admin/town-profile", headers=customer).status_code == 403
