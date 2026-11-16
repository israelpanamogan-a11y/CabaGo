"""Model -> JSON serializers.

These intentionally mirror the original REST API contract field for field so
the existing Flutter client keeps working unchanged. When a field is added
here it must be additive only; removing/renaming breaks the app.
"""
from __future__ import annotations

from datetime import datetime


def money(value) -> float:
    return round(float(value or 0), 2)


def timestamp(value: datetime | None) -> str | None:
    """Naive UTC datetime -> ISO-8601 with a trailing Z (what Flutter parses)."""
    if not value:
        return None
    return value.isoformat(timespec="seconds") + "Z"


def serialize_restaurant(r) -> dict:
    return {
        "id": r.id,
        "name": r.name,
        "category": (
            {"id": r.category.id, "name": r.category.name, "icon": r.category.icon}
            if r.category
            else None
        ),
        "cuisine": r.cuisine,
        "tags": r.tags,
        "description": r.description,
        "image_url": r.image_url,
        "badge": r.badge,
        "rating": money(r.rating),
        "rating_count": r.rating_count,
        "price_range": r.price_range,
        "delivery_fee": money(r.delivery_fee),
        "delivery_time_min": r.delivery_time_min,
        "delivery_time_max": r.delivery_time_max,
        "is_featured": r.is_featured,
        "is_active": r.is_active,
        "is_open": r.is_open,
        "opening_hours": r.opening_hours,
        "busy_extra_minutes": r.busy_extra_minutes if r.busy_extra_minutes is not None else 0,
        "owner_user_id": r.owner_user_id,
    }


def serialize_menu_item(m) -> dict:
    return {
        "id": m.id,
        "restaurant_id": m.restaurant_id,
        "name": m.name,
        "description": m.description,
        "price": money(m.price),
        "calories": m.calories,
        "image_url": m.image_url,
        "tag": m.tag,
        "is_bestseller": m.is_bestseller,
        "is_available": m.is_available,
    }


def serialize_address(a) -> dict:
    return {
        "id": a.id,
        "user_id": a.user_id,
        "label": a.label,
        "street": a.street,
        "apt": a.apt,
        "barangay": a.barangay,
        "city": a.city,
        "landmark": getattr(a, "landmark", None),
        "is_default": a.is_default,
    }


def serialize_user(u) -> dict:
    return {
        "id": u.id,
        "full_name": u.full_name,
        "email": u.email,
        "phone": u.phone,
        "role": u.role_name,
        "is_active": u.is_active,
        "created_at": timestamp(u.created_at),
    }


def serialize_me(u) -> dict:
    """Compact profile used by /auth/* and /users/me (same shape as before).

    The contact number is decrypted here (protection 13): the database
    only holds AES-256 ciphertext, and only the owner gets the readable
    value back.
    """
    phone = u.phone
    if getattr(u, "phone_ciphertext", None):
        try:
            from .core.encryption import decrypt_field

            phone = decrypt_field(u.phone_ciphertext) or u.phone
        except ValueError:
            phone = u.phone
    return {
        "id": u.id,
        "full_name": u.full_name,
        "first_name": u.first_name or (u.full_name.split(" ")[0] if u.full_name else ""),
        "last_name": u.last_name,
        "email": u.email,
        "username": getattr(u, "username", None),
        "phone": phone,
        "role": u.role_name,
        # --- IT 107 system fields, so the client can act on them ---------
        "cuisine_preference": getattr(u, "cuisine_preference", None),
        "allergies": getattr(u, "allergies", None),
        "delivery_landmark": getattr(u, "delivery_landmark", None),
    }


def _viewer_is_assigned_rider(order, viewer) -> bool:
    """True when *viewer* is the rider this delivery is assigned to."""
    if viewer is None or getattr(viewer, "role_name", "") != "rider":
        return False
    profile = getattr(viewer, "rider_profile", None)
    delivery = getattr(order, "delivery", None)
    if not profile or not delivery:
        return False
    return delivery.rider_id == profile.id


def _viewer_owns_restaurant(order, viewer) -> bool:
    """True when *viewer* owns the kitchen this order belongs to."""
    if viewer is None or getattr(viewer, "role_name", "") != "restaurant":
        return False
    restaurant = getattr(order, "restaurant", None)
    return bool(restaurant and restaurant.owner_user_id == viewer.id)


def customer_context(order, viewer) -> dict:
    """The IT 107 system fields, filtered by who is looking.

    Permission model (handout protection 13 - the contact number is
    confidential, so it is never handed out wholesale):

    | field                | customer | kitchen | assigned rider | admin |
    |----------------------|----------|---------|----------------|-------|
    | allergies            | yes      | yes     | yes            | yes   |
    | cuisine_preference   | yes      | yes     | no             | yes   |
    | delivery_landmark    | yes      | no      | yes            | yes   |
    | contact_number       | own      | masked  | FULL           | masked|

    Only the rider actually carrying the bag gets a callable number; the
    kitchen gets the allergy information (that is a food-safety matter) but
    never the phone number.
    """
    is_customer = viewer is not None and viewer.id == order.user_id
    is_admin = viewer is not None and getattr(viewer, "role_name", "") == "admin"
    is_kitchen = _viewer_owns_restaurant(order, viewer)
    is_rider = _viewer_is_assigned_rider(order, viewer)

    allergies = None
    if is_customer or is_admin or is_kitchen or is_rider:
        allergies = order.customer_allergies

    cuisine = None
    if is_customer or is_admin or is_kitchen:
        cuisine = order.customer_cuisine_preference

    landmark = None
    if is_customer or is_admin or is_rider:
        landmark = order.customer_delivery_landmark

    # The contact number is decrypted on demand - it is never stored in
    # cleartext on the order row.
    contact = None
    contact_masked = False
    customer = getattr(order, "customer", None)
    if customer is not None:
        plain = customer.phone
        if getattr(customer, "phone_ciphertext", None):
            try:
                from .core.encryption import decrypt_field

                plain = decrypt_field(customer.phone_ciphertext) or customer.phone
            except ValueError:
                plain = customer.phone
        if plain:
            if is_rider or is_customer:
                contact = plain
            else:
                from .core.encryption import mask_phone

                contact = mask_phone(plain)
                contact_masked = True

    return {
        "allergies": allergies,
        "cuisine_preference": cuisine,
        "delivery_landmark": landmark,
        "contact_number": contact,
        "contact_masked": contact_masked,
        # Who the viewer is, so the client can explain why a field is hidden.
        "can_call_customer": bool(is_rider and contact),
        "can_see_allergies": bool(allergies),
    }


def serialize_order(o, include_items: bool = True, viewer=None) -> dict:
    data = {
        "id": o.id,
        "user_id": o.user_id,
        # The kitchen needs to know who the order is for - it greets them
        # by name at the counter.
        "customer_name": getattr(o.customer, "full_name", None),
        "restaurant": serialize_restaurant(o.restaurant) if o.restaurant else None,
        "address": serialize_address(o.address) if o.address else None,
        "status": o.status,
        "subtotal": money(o.subtotal),
        "delivery_fee": money(o.delivery_fee),
        "service_fee": money(o.service_fee),
        "discount": money(o.discount),
        "total": money(o.total),
        "promo_code": o.promo_code,
        "payment_method": o.payment_method,
        "customer_note": o.customer_note,
        "cancel_reason": o.cancel_reason,
        "accept_by": timestamp(o.accept_by),
        "placed_at": timestamp(o.placed_at),
        "delivered_at": timestamp(o.delivered_at),
    }
    if include_items:
        data["order_items"] = [
            {
                "id": oi.id,
                "menu_item_id": oi.menu_item_id,
                "name": (
                    oi.name_snapshot
                    or (oi.menu_item.name if oi.menu_item else None)
                ),
                "quantity": oi.quantity,
                "unit_price": money(oi.unit_price),
            }
            for oi in o.order_items
        ]
    if o.payment:
        data["payment"] = {
            "id": o.payment.id,
            "method": o.payment.method,
            "status": o.payment.status,
            "amount": money(o.payment.amount),
        }
    if o.delivery:
        rider_user = o.delivery.rider.user if o.delivery.rider else None
        data["delivery"] = {
            "id": o.delivery.id,
            "status": o.delivery.status,
            "rider_id": o.delivery.rider_id,
            "rider_name": rider_user.full_name if rider_user else None,
        }
    # The IT 107 system fields, filtered by who is asking.
    data["customer_context"] = customer_context(o, viewer)
    return data


def serialize_status_history(h) -> dict:
    return {"status": h.status, "note": h.note, "created_at": timestamp(h.created_at)}


def serialize_promo(p) -> dict:
    return {
        "code": p.code,
        "discount_type": p.discount_type,
        "discount_value": money(p.discount_value),
        "min_order": money(p.min_order),
        "is_active": p.is_active,
        "description": p.description,
        "times_used": p.times_used if p.times_used is not None else 0,
        "expires_at": timestamp(p.expires_at),
        "max_uses": p.max_uses,
    }


def serialize_barangay(b) -> dict:
    return {
        "id": b.id,
        "name": b.name,
        "delivery_fee": money(b.delivery_fee) if b.delivery_fee is not None else None,
        "is_deliverable": b.is_deliverable,
    }


def serialize_category(c) -> dict:
    return {
        "id": c.id,
        "name": c.name,
        "icon": c.icon,
        "sort_order": c.sort_order,
        "is_active": c.is_active,
    }


def serialize_review(r) -> dict:
    return {
        "id": r.id,
        "order_id": r.order_id,
        "restaurant_id": r.restaurant_id,
        "user_id": r.user_id,
        "rating": r.rating,
        "comment": r.comment,
        "created_at": timestamp(r.created_at),
    }


def serialize_order_review(r) -> dict:
    """Review + who wrote it (owner reviews tab)."""
    data = serialize_review(r)
    data["customer_name"] = r.user.full_name if r.user else None
    data["dishes"] = [
        name
        for name in (
            item.name_snapshot or (item.menu_item.name if item.menu_item else None)
            for item in (r.order.order_items if r.order else [])
        )
        if name
    ]
    return data
