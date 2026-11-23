"""Users table: last-active value and the Suspend / Reactivate action.

The admin mockup gives every row one button - Suspend while active,
Reactivate once suspended - plus a LAST ACTIVE column. The column is read
from the security trail (activity_log), and suspension must be the real
thing the login flow checks, not a cosmetic flag.
"""

from __future__ import annotations

from api.db.base import utcnow
from api.db.models import ActivityLog, User
from tests.helpers import API, TEST_PASSWORD, auth, captcha

ADMIN = "admin@test.ph"
CUSTOMER = "customer@test.ph"


def _admin_headers(client) -> dict[str, str]:
    return auth(client, ADMIN, TEST_PASSWORD)


def _customer_row(client, headers) -> dict:
    payload = client.get(f"{API}/admin/users?per_page=50", headers=headers).json()
    return next(u for u in payload["items"] if u["email"] == CUSTOMER)


def test_users_list_includes_last_active(client, seed, db):
    headers = _admin_headers(client)

    # File one security event for the customer, so LAST ACTIVE has a real
    # source rather than the creation-time fallback.
    customer = db.query(User).filter(User.email == CUSTOMER).one()
    db.add(
        ActivityLog(
            event_type="login_success",
            username_typed="customer01",
            user_id=customer.id,
            created_at=utcnow(),
        )
    )
    db.commit()

    payload = client.get(f"{API}/admin/users?per_page=50", headers=headers).json()
    assert payload["items"]
    for item in payload["items"]:
        assert item.get("last_active_at"), "every row needs a LAST ACTIVE value"
    row = next(u for u in payload["items"] if u["email"] == CUSTOMER)
    assert row["last_active_at"]


def test_suspend_blocks_login_then_reactivate_restores_it(client, seed):
    headers = _admin_headers(client)
    target = _customer_row(client, headers)

    suspended = client.patch(
        f"{API}/admin/users/{target['id']}/status",
        json={"is_active": False},
        headers=headers,
    )
    assert suspended.status_code == 200
    assert suspended.json()["user"]["is_active"] is False

    # A suspended account is refused after the password check, so the
    # message is unambiguous ("deactivated"), not the generic failure.
    captcha_id, code = captcha()
    login = client.post(
        f"{API}/auth/login",
        json={
            "username": target["email"],
            "password": TEST_PASSWORD,
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert login.status_code == 403
    assert "deactivated" in login.json()["error"]["message"].lower()

    active = client.patch(
        f"{API}/admin/users/{target['id']}/status",
        json={"is_active": True},
        headers=headers,
    )
    assert active.status_code == 200
    assert active.json()["user"]["is_active"] is True

    captcha_id, code = captcha()
    restored = client.post(
        f"{API}/auth/login",
        json={
            "username": target["email"],
            "password": TEST_PASSWORD,
            "captcha": code,
            "captcha_id": captcha_id,
        },
    )
    assert restored.status_code == 200


def test_suspension_is_audited(client, seed):
    headers = _admin_headers(client)
    target = _customer_row(client, headers)
    client.patch(
        f"{API}/admin/users/{target['id']}/status",
        json={"is_active": False},
        headers=headers,
    )
    logs = client.get(f"{API}/admin/audit-logs?per_page=20", headers=headers).json()
    actions = [entry["action"] for entry in logs["items"]]
    assert "user.suspended" in actions


def test_admin_cannot_suspend_themselves(client, seed):
    headers = _admin_headers(client)
    me = client.get(f"{API}/auth/me", headers=headers).json()["user"]
    response = client.patch(
        f"{API}/admin/users/{me['id']}/status",
        json={"is_active": False},
        headers=headers,
    )
    assert response.status_code == 400