"""IT 107 system fields: wire the four system-defined fields to the delivery.

The handout asks for four system-defined fields on the customer record:

    Contact Number  |  Cuisine Preference  |  Allergies / Restrictions
    |  Delivery Landmark

Until now they were captured at registration, validated and stored - but
nothing downstream ever read them, so they did no work.

This migration gives them somewhere to go:

  * ``addresses.landmark``              - the landmark for *this* address
                                         ("near 7-Eleven"), so a rider can
                                         find the house.
  * ``orders.customer_allergies``       - snapshot of the customer's allergies
                                         at the moment they ordered, so the
                                         kitchen sees what was declared then
                                         (editing the profile later must not
                                         rewrite the history of an order).
  * ``orders.customer_cuisine_preference`` - snapshot of the cuisine preference.
  * ``orders.customer_delivery_landmark``   - snapshot of the landmark that
                                         was in force for this delivery.

The contact number is deliberately NOT copied onto the order: it stays in
``users.phone_ciphertext`` (AES-256-GCM) and is decrypted on demand for the
one role that needs it - the rider assigned to that delivery. Copying the
plaintext here would defeat the encryption.

Existing rows are backfilled from each customer's current profile so the
history reads correctly from day one.

Revision ID: b7e2c4a19f30
Revises:      c5d2f81a9b40 (IT 107 security layer)
"""
from __future__ import annotations

import sqlalchemy as sa
from alembic import op

revision = "b7e2c4a19f30"
down_revision = "c5d2f81a9b40"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("addresses", sa.Column("landmark", sa.String(length=100)))
    op.add_column(
        "orders", sa.Column("customer_allergies", sa.String(length=100))
    )
    op.add_column(
        "orders",
        sa.Column("customer_cuisine_preference", sa.String(length=30)),
    )
    op.add_column(
        "orders", sa.Column("customer_delivery_landmark", sa.String(length=100))
    )

    # Backfill: snapshot each customer's current profile onto their orders.
    op.execute(
        """
        UPDATE orders o
        SET customer_allergies = u.allergies,
            customer_cuisine_preference = u.cuisine_preference,
            customer_delivery_landmark = u.delivery_landmark
        FROM users u
        WHERE u.id = o.user_id
        """
    )


def downgrade() -> None:
    op.drop_column("orders", "customer_delivery_landmark")
    op.drop_column("orders", "customer_cuisine_preference")
    op.drop_column("orders", "customer_allergies")
    op.drop_column("addresses", "landmark")
