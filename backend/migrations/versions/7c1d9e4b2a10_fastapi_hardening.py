"""fastapi hardening: idempotency, item snapshots, audit trail

Revision ID: 7c1d9e4b2a10
Revises: 5161293a74e8
Create Date: 2026-10-29 10:00:00.000000

Additive only — safe to run against the live `cabago_v2` database:

* orders.idempotency_key + unique (user_id, idempotency_key)
* order_items.name_snapshot (backfilled from menu_items)
* audit_logs table for sensitive administrative actions
"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = "7c1d9e4b2a10"
down_revision = "5161293a74e8"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "orders",
        sa.Column("idempotency_key", sa.String(length=64), nullable=True),
    )
    op.create_index(
        "uq_orders_user_idempotency",
        "orders",
        ["user_id", "idempotency_key"],
        unique=True,
    )

    op.add_column(
        "order_items",
        sa.Column("name_snapshot", sa.String(length=120), nullable=True),
    )
    op.execute(
        """
        UPDATE order_items
           SET name_snapshot = menu_items.name
          FROM menu_items
         WHERE menu_items.id = order_items.menu_item_id
           AND order_items.name_snapshot IS NULL
        """
    )

    op.create_table(
        "audit_logs",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("actor_user_id", sa.Integer(), nullable=True),
        sa.Column("action", sa.String(length=60), nullable=False),
        sa.Column("resource_type", sa.String(length=40), nullable=True),
        sa.Column("resource_id", sa.String(length=60), nullable=True),
        sa.Column("detail", sa.String(length=500), nullable=True),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(["actor_user_id"], ["users.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_audit_logs_action", "audit_logs", ["action"])
    op.create_index("ix_audit_logs_created_at", "audit_logs", ["created_at"])


def downgrade() -> None:
    op.drop_index("ix_audit_logs_created_at", table_name="audit_logs")
    op.drop_index("ix_audit_logs_action", table_name="audit_logs")
    op.drop_table("audit_logs")

    op.drop_column("order_items", "name_snapshot")

    op.drop_index("uq_orders_user_idempotency", table_name="orders")
    op.drop_column("orders", "idempotency_key")
