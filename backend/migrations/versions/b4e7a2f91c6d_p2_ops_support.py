"""P2 ops: cancel reasons, accept deadline, opening hours, promo caps,
rider remittance, notifications

Revision ID: b4e7a2f91c6d
Revises: 7c1d9e4b2a10
Create Date: 2026-10-29 12:00:00.000000

Additive only — safe to run against the live `cabago_v2` database:

* orders.cancel_reason, orders.accept_by (auto-cancel deadline)
* restaurants.opening_hours, restaurants.busy_extra_minutes
* promo_codes.times_used (backfilled from delivered/total usage is not
  possible retroactively — starts at 0), expires_at, max_uses
* riders.cash_remitted
* notifications table + user/unread indexes
"""
from alembic import op
import sqlalchemy as sa


# revision identifiers, used by Alembic.
revision = "b4e7a2f91c6d"
down_revision = "7c1d9e4b2a10"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "orders",
        sa.Column("cancel_reason", sa.String(length=120), nullable=True),
    )
    op.add_column(
        "orders",
        sa.Column("accept_by", sa.DateTime(), nullable=True),
    )

    op.add_column(
        "restaurants",
        sa.Column("opening_hours", sa.Text(), nullable=True),
    )
    op.add_column(
        "restaurants",
        sa.Column("busy_extra_minutes", sa.SmallInteger(), nullable=True),
    )
    op.execute("UPDATE restaurants SET busy_extra_minutes = 0 WHERE busy_extra_minutes IS NULL")

    op.add_column(
        "promo_codes",
        sa.Column("times_used", sa.Integer(), nullable=False, server_default="0"),
    )
    op.add_column(
        "promo_codes",
        sa.Column("expires_at", sa.DateTime(), nullable=True),
    )
    op.add_column(
        "promo_codes",
        sa.Column("max_uses", sa.Integer(), nullable=True),
    )

    op.add_column(
        "riders",
        sa.Column(
            "cash_remitted",
            sa.Numeric(8, 2),
            nullable=False,
            server_default="0",
        ),
    )

    op.create_table(
        "notifications",
        sa.Column("id", sa.Integer(), nullable=False),
        sa.Column("user_id", sa.Integer(), nullable=False),
        sa.Column("title", sa.String(length=120), nullable=False),
        sa.Column("body", sa.String(length=500), nullable=True),
        sa.Column("order_id", sa.Integer(), nullable=True),
        sa.Column("is_read", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.ForeignKeyConstraint(["user_id"], ["users.id"]),
        sa.ForeignKeyConstraint(["order_id"], ["orders.id"]),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index("ix_notifications_user_id", "notifications", ["user_id"])
    op.create_index(
        "ix_notifications_user_unread", "notifications", ["user_id", "is_read"]
    )
    op.create_index("ix_notifications_created_at", "notifications", ["created_at"])


def downgrade() -> None:
    op.drop_index("ix_notifications_created_at", table_name="notifications")
    op.drop_index("ix_notifications_user_unread", table_name="notifications")
    op.drop_index("ix_notifications_user_id", table_name="notifications")
    op.drop_table("notifications")

    op.drop_column("riders", "cash_remitted")

    op.drop_column("promo_codes", "max_uses")
    op.drop_column("promo_codes", "expires_at")
    op.drop_column("promo_codes", "times_used")

    op.drop_column("restaurants", "busy_extra_minutes")
    op.drop_column("restaurants", "opening_hours")

    op.drop_column("orders", "accept_by")
    op.drop_column("orders", "cancel_reason")
