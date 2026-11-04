"""P5 feature tests: image uploads (validation + storage) and the owner
storefront fields (opening hours, busy-mode buffer, profile whitelist)."""
from __future__ import annotations

from pathlib import Path

from api.core.config import get_settings
from tests.helpers import API, auth

# Any bytes will do — the endpoint validates extension + size, not magic.
FAKE_PNG = b"\x89PNG\r\n\x1a\n" + b"cabago-p5-test-image"


# ---- uploads -----------------------------------------------------------

def test_upload_requires_auth(client, seed):
    response = client.post(
        f"{API}/uploads", files={"file": ("photo.png", FAKE_PNG, "image/png")}
    )
    assert response.status_code == 401


def test_upload_rejects_bad_extension(client, seed):
    owner = auth(client, "owner1@test.ph")
    response = client.post(
        f"{API}/uploads",
        headers=owner,
        data={"folder": "restaurants"},
        files={"file": ("notes.txt", b"plain text", "text/plain")},
    )
    assert response.status_code == 400
    body = response.json()
    assert body["success"] is False
    assert "Images only" in body["error"]["message"]


def test_upload_rejects_unknown_folder(client, seed):
    owner = auth(client, "owner1@test.ph")
    response = client.post(
        f"{API}/uploads",
        headers=owner,
        data={"folder": "../../etc"},
        files={"file": ("photo.png", FAKE_PNG, "image/png")},
    )
    assert response.status_code == 400
    body = response.json()
    assert body["success"] is False
    assert "folder" in (body["error"].get("errors") or {})


def test_upload_rejects_oversized_image(client, seed):
    owner = auth(client, "owner1@test.ph")
    limit = get_settings().upload_max_bytes
    response = client.post(
        f"{API}/uploads",
        headers=owner,
        data={"folder": "misc"},
        files={"file": ("big.png", b"x" * (limit + 1), "image/png")},
    )
    assert response.status_code == 400
    assert "too large" in response.text


def test_upload_stores_file_and_returns_url(client, seed):
    owner = auth(client, "owner1@test.ph")
    response = client.post(
        f"{API}/uploads",
        headers=owner,
        data={"folder": "restaurants"},
        files={"file": ("photo.png", FAKE_PNG, "image/png")},
    )
    assert response.status_code == 201, response.text
    payload = response.json()
    url = payload["file_url"]
    relative = payload["relative_path"]
    assert url.endswith(".png")
    assert "/uploads/restaurants/" in url
    # The bytes really land on disk (and we clean up after ourselves).
    # relative_path is rooted at "uploads/", while upload_folder already
    # points at that directory — so strip the prefix to join.
    disk_relative = relative.removeprefix("uploads/")
    target = Path(get_settings().upload_folder) / disk_relative
    try:
        assert target.exists()
        assert target.read_bytes() == FAKE_PNG
    finally:
        target.unlink(missing_ok=True)


# ---- owner storefront fields (P5: hours + busy mode) -------------------

def test_owner_sets_opening_hours_and_busy_mode(client, seed):
    owner = auth(client, "owner1@test.ph")
    response = client.patch(
        f"{API}/restaurants/{seed['r1']}",
        headers=owner,
        json={
            "opening_hours": "Mon-Fri 8:00 AM - 8:00 PM; Sat-Sun 9:00 AM - 3:00 PM",
            "busy_extra_minutes": 45,
        },
    )
    assert response.status_code == 200, response.text
    restaurant = response.json()["restaurant"]
    assert restaurant["opening_hours"].startswith("Mon-Fri")
    assert restaurant["busy_extra_minutes"] == 45

    # Reflected on the portal home the settings screen reads from.
    me = client.get(f"{API}/restaurants/me", headers=owner).json()["restaurant"]
    assert me["opening_hours"] == restaurant["opening_hours"]
    assert me["busy_extra_minutes"] == 45


def test_owner_busy_mode_bounds(client, seed):
    owner = auth(client, "owner1@test.ph")
    # Out-of-range values hit the shared validation envelope (400 VALIDATION).
    for value in (-1, 181):
        response = client.patch(
            f"{API}/restaurants/{seed['r1']}",
            headers=owner,
            json={"busy_extra_minutes": value},
        )
        assert response.status_code == 400, (value, response.text)
        assert "busy_extra_minutes" in response.json()["error"]["errors"]
    # The slider's endpoints are valid.
    for value in (0, 180):
        response = client.patch(
            f"{API}/restaurants/{seed['r1']}",
            headers=owner,
            json={"busy_extra_minutes": value},
        )
        assert response.status_code == 200, response.text


def test_owner_profile_whitelist_blocks_admin_fields(client, seed):
    """Owners can't smuggle admin-only fields through the profile PATCH."""
    # r2 (owner2's) is not featured — try to promote it via the profile PATCH.
    owner2 = auth(client, "owner2@test.ph")
    response = client.patch(
        f"{API}/restaurants/{seed['r2']}",
        headers=owner2,
        json={
            "is_featured": True,   # not owner-editable
            "is_active": False,    # not owner-editable
            "opening_hours": "Open daily 9:00 AM - 9:00 PM",
        },
    )
    assert response.status_code == 200, response.text
    restaurant = response.json()["restaurant"]
    assert restaurant["opening_hours"] == "Open daily 9:00 AM - 9:00 PM"
    assert restaurant["is_featured"] is False
    assert restaurant["is_active"] is True


def test_owner_cannot_patch_foreign_or_nonowned_restaurant(client, seed):
    owner1 = auth(client, "owner1@test.ph")
    # r2 belongs to owner2; r3 has no owner.
    for rid in (seed["r2"], seed["r3"]):
        response = client.patch(
            f"{API}/restaurants/{rid}",
            headers=owner1,
            json={"opening_hours": "nope"},
        )
        assert response.status_code == 403, (rid, response.text)


def test_customer_cannot_patch_restaurant(client, seed):
    customer = auth(client, "customer@test.ph")
    response = client.patch(
        f"{API}/restaurants/{seed['r1']}",
        headers=customer,
        json={"opening_hours": "nope"},
    )
    assert response.status_code == 403
    assert response.json()["success"] is False
