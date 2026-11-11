"""Town (Cabadbaran) profile + coverage settings.

Stored in the existing key/value ``app_settings`` table — no migration
needed. Operating hours are stored as one compact JSON value under
``town_hours`` with short day keys; the cap lives in one row
(String(255)), so keep the payload terse.
"""
from __future__ import annotations

import json
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..db.models import AppSetting
from ..core.exceptions import ApiError
from ..db.models import Barangay

DAYS_FULL = [
    "Monday", "Tuesday", "Wednesday", "Thursday",
    "Friday", "Saturday", "Sunday",
]
DAYS_SHORT = ["mon", "tue", "wed", "thu", "fri", "sat", "sun"]
DAY_TO_SHORT = dict(zip(DAYS_FULL, DAYS_SHORT))
SHORT_TO_DAY = dict(zip(DAYS_SHORT, DAYS_FULL))

SCALAR_KEYS = (
    "town_name",
    "town_province",
    "town_country",
    "town_timezone",
    "town_accepting_orders",
    "town_base_delivery_fee",
    "town_min_order",
    "town_included_km",
    "town_fee_per_km",
    "town_eta_min",
    "town_eta_max",
    "town_last_order_minutes",
)

DEFAULTS = {
    "town_name": "Cabadbaran",
    "town_province": "Agusan del Norte",
    "town_country": "Philippines",
    "town_timezone": "Asia/Manila (UTC+8)",
    "town_accepting_orders": "true",
    "town_base_delivery_fee": "35.00",
    "town_min_order": "100.00",
    "town_included_km": "3",
    "town_fee_per_km": "10.00",
    "town_eta_min": "30",
    "town_eta_max": "45",
    "town_last_order_minutes": "15",
}

DEFAULT_HOURS = {
    "mon": [1, "08:00", "21:00"],
    "tue": [1, "08:00", "21:00"],
    "wed": [1, "08:00", "21:00"],
    "thu": [1, "08:00", "21:00"],
    "fri": [1, "08:00", "22:00"],
    "sat": [1, "08:00", "22:00"],
    "sun": [1, "09:00", "20:00"],
}

_HOURS_KEY = "town_hours"


def _raw_rows(db: Session) -> dict[str, str]:
    return {
        row.key: row.value
        for row in db.scalars(
            select(AppSetting).where(
                AppSetting.key.in_((*SCALAR_KEYS, _HOURS_KEY))
            )
        ).all()
    }


def _num(rows: dict[str, str], key: str, cast=float):
    try:
        return cast(rows.get(key) or DEFAULTS[key])
    except (TypeError, ValueError):
        return cast(DEFAULTS[key])


def _parse_hours(raw: str | None) -> list[dict]:
    data = None
    if raw:
        try:
            parsed = json.loads(raw)
            if isinstance(parsed, dict):
                data = {short: parsed[short] for short in DAYS_SHORT if short in parsed}
        except (TypeError, ValueError):
            data = None
    source = data or DEFAULT_HOURS
    hours = []
    for day, short in zip(DAYS_FULL, DAYS_SHORT):
        entry = source.get(short, DEFAULT_HOURS[short])
        # entry: [enabled(0/1), "HH:MM", "HH:MM"]
        try:
            enabled, open_, close = entry
            hours.append({
                "day": day,
                "open": str(open_),
                "close": str(close),
                "enabled": bool(int(enabled)),
            })
        except (TypeError, ValueError):
            default_entry = DEFAULT_HOURS[short]
            hours.append({
                "day": day,
                "open": default_entry[1],
                "close": default_entry[2],
                "enabled": True,
            })
    return hours


def get_town_profile(db: Session) -> dict:
    rows = _raw_rows(db)
    return {
        "town_id": "TWN-001",
        "name": rows.get("town_name") or DEFAULTS["town_name"],
        "province": rows.get("town_province") or DEFAULTS["town_province"],
        "country": rows.get("town_country") or DEFAULTS["town_country"],
        "timezone": rows.get("town_timezone") or DEFAULTS["town_timezone"],
        "accepting_orders": (rows.get("town_accepting_orders") or "true").strip().lower() != "false",
        "delivery": {
            "base_delivery_fee": _num(rows, "town_base_delivery_fee", float),
            "minimum_order": _num(rows, "town_min_order", float),
            "included_km": _num(rows, "town_included_km", int),
            "fee_per_km": _num(rows, "town_fee_per_km", float),
            "eta_min": _num(rows, "town_eta_min", int),
            "eta_max": _num(rows, "town_eta_max", int),
            "last_order_minutes": _num(rows, "town_last_order_minutes", int),
        },
        "hours": _parse_hours(rows.get(_HOURS_KEY)),
    }


def _write_setting(db: Session, key: str, value: str) -> None:
    row = db.get(AppSetting, key)
    if row:
        row.value = value
    else:
        db.add(AppSetting(key=key, value=value))


def _summarize_changes(before: dict, after: dict) -> str:
    parts: list[str] = []

    def num_str(v) -> str:
        return f"{float(v):g}"

    for key in ("name", "province", "country", "timezone"):
        if before[key] != after[key]:
            parts.append(f"{key} {before[key]} -> {after[key]}")
    if before["accepting_orders"] != after["accepting_orders"]:
        parts.append(
            f"accepting_orders {before['accepting_orders']} -> {after['accepting_orders']}"
        )
    for key in before["delivery"]:
        if before["delivery"][key] != after["delivery"][key]:
            parts.append(
                f"{key} {num_str(before['delivery'][key])} -> {num_str(after['delivery'][key])}"
            )
    before_hours = {h["day"]: h for h in before["hours"]}
    changed_days = [
        h["day"]
        for h in after["hours"]
        if before_hours.get(h["day"]) != h
    ]
    if changed_days:
        parts.append(f"hours changed: {', '.join(changed_days)}")
    return "; ".join(parts)[:480] or "town profile updated"


def update_town_profile(db: Session, data: dict) -> tuple[dict, str]:
    before = get_town_profile(db)

    delivery = data["delivery"]
    _write_setting(db, "town_name", (data["name"] or "").strip())
    _write_setting(db, "town_province", (data["province"] or "").strip())
    _write_setting(db, "town_country", (data["country"] or "").strip())
    _write_setting(db, "town_timezone", (data["timezone"] or "").strip())
    _write_setting(
        db,
        "town_accepting_orders",
        "true" if data["accepting_orders"] else "false",
    )
    _write_setting(db, "town_base_delivery_fee", f"{Decimal(str(delivery['base_delivery_fee'])):.2f}")
    _write_setting(db, "town_min_order", f"{Decimal(str(delivery['minimum_order'])):.2f}")
    _write_setting(db, "town_included_km", str(int(delivery["included_km"])))
    _write_setting(db, "town_fee_per_km", f"{Decimal(str(delivery['fee_per_km'])):.2f}")
    _write_setting(db, "town_eta_min", str(int(delivery["eta_min"])))
    _write_setting(db, "town_eta_max", str(int(delivery["eta_max"])))
    _write_setting(db, "town_last_order_minutes", str(int(delivery["last_order_minutes"])))

    compact = {
        DAY_TO_SHORT[entry["day"]]: [
            1 if entry["enabled"] else 0,
            entry["open"],
            entry["close"],
        ]
        for entry in data["hours"]
    }
    serialized = json.dumps(compact, separators=(",", ":"))
    if len(serialized) > 255:
        # Defensive: String(255) column. Compact payloads measured ~170.
        raise ApiError(400, "Hours payload too large.")
    _write_setting(db, _HOURS_KEY, serialized)
    db.commit()

    after = get_town_profile(db)
    detail = _summarize_changes(before, after)
    return after, detail


def set_barangay_coverage(
    db: Session, barangay_id: int, data: dict
) -> tuple[Barangay, str]:
    barangay = db.get(Barangay, barangay_id)
    if not barangay:
        raise ApiError(404, "Barangay not found.")
    parts: list[str] = [barangay.name]
    if data.get("is_deliverable") is not None:
        old = "deliverable" if barangay.is_deliverable else "not deliverable"
        barangay.is_deliverable = bool(data["is_deliverable"])
        new = "deliverable" if barangay.is_deliverable else "not deliverable"
        parts.append(f"{old} -> {new}")
    if data.get("delivery_fee") is not None:
        old_fee = f"{barangay.delivery_fee:g}" if barangay.delivery_fee is not None else "default"
        barangay.delivery_fee = Decimal(str(data["delivery_fee"]))
        parts.append(f"fee {old_fee} -> {barangay.delivery_fee:g}")
    db.commit()
    db.refresh(barangay)
    return barangay, "; ".join(parts)
