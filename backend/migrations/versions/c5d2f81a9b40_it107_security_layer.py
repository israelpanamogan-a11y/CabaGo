"""IT 107 security layer: activity log, OTPs, lockout, questions, history

Revision ID: c5d2f81a9b40
Revises: b4e7a2f91c6d
Create Date: 2026-11-11 09:00:00.000000

Additive only - safe to run against the live `cabago_v2` database:

* users: id_number, username, split names, birthdate/age, six-part
  address, the three system fields (cuisine / allergies / landmark),
  privacy_consent_at, email_verified_at and the AES-256 contact number
  (phone_ciphertext + phone_index). `users.phone` keeps only a masked
  hint from now on.
* activity_log      - append-only security trail (handout §13.4)
* otp_codes         - hashed one-time passwords (handout §6)
* login_attempts    - consecutive failures per account (handout §8.3)
* security_answers  - the three authentication questions, hashed (§5)
* password_history  - the last three password hashes (§11)
* ip_blocks         - blocked IP addresses (protection 5)
* security_flags    - findings written by scripts/monitor.py (§14)
"""
from alembic import op
import sqlalchemy as sa

# revision identifiers, used by Alembic.
revision = "c5d2f81a9b40"
down_revision = "b4e7a2f91c6d"
branch_labels = None
depends_on = None


def upgrade() -> None:
    # --- users: registration + protected fields ----------------------
    op.add_column("users", sa.Column("id_number", sa.String(length=20), nullable=True))
    op.add_column("users", sa.Column("username", sa.String(length=32), nullable=True))
    op.add_column("users", sa.Column("first_name", sa.String(length=24), nullable=True))
    op.add_column("users", sa.Column("middle_name", sa.String(length=24), nullable=True))
    op.add_column("users", sa.Column("last_name", sa.String(length=24), nullable=True))
    op.add_column("users", sa.Column("name_extension", sa.String(length=8), nullable=True))
    op.add_column("users", sa.Column("birthdate", sa.DateTime(), nullable=True))
    op.add_column("users", sa.Column("age", sa.SmallInteger(), nullable=True))
    op.add_column("users", sa.Column("purok_street", sa.String(length=50), nullable=True))
    op.add_column("users", sa.Column("address_barangay", sa.String(length=50), nullable=True))
    op.add_column("users", sa.Column("address_city", sa.String(length=50), nullable=True))
    op.add_column("users", sa.Column("address_province", sa.String(length=50), nullable=True))
    op.add_column("users", sa.Column("address_country", sa.String(length=50), nullable=True))
    op.add_column("users", sa.Column("zip_code", sa.String(length=4), nullable=True))
    op.add_column("users", sa.Column("cuisine_preference", sa.String(length=30), nullable=True))
    op.add_column("users", sa.Column("allergies", sa.String(length=100), nullable=True))
    op.add_column("users", sa.Column("delivery_landmark", sa.String(length=100), nullable=True))
    op.add_column("users", sa.Column("privacy_consent_at", sa.DateTime(), nullable=True))
    op.add_column("users", sa.Column("email_verified_at", sa.DateTime(), nullable=True))
    op.add_column("users", sa.Column("phone_ciphertext", sa.Text(), nullable=True))
    op.add_column("users", sa.Column("phone_index", sa.String(length=64), nullable=True))

    op.create_index("ix_users_id_number", "users", ["id_number"], unique=True)
    op.create_index("ix_users_username", "users", ["username"], unique=True)
    op.create_index("ix_users_phone_index", "users", ["phone_index"])

    # Existing accounts keep working: they have no username yet, so give
    # them one derived from the email local-part (unique + seeded length).
    op.execute(
        """
        UPDATE users
           SET username = LEFT(
                   regexp_replace(split_part(email, '@', 1), '[^A-Za-z0-9]', '', 'g'),
                   20)
           WHERE username IS NULL
        """
    )
    # Any collision (two similar emails) gets a numeric suffix.
    op.execute(
        """
        UPDATE users u
           SET username = LEFT(u.username, 17) || u.id::text
          FROM users v
         WHERE u.username = v.username
           AND u.id > v.id
           AND u.username IS NOT NULL
        """
    )

    # --- activity_log (handout §13.4) -------------------------------
    op.create_table(
        "activity_log",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("event_type", sa.String(length=40), nullable=False),
        sa.Column("username_typed", sa.String(length=120), nullable=True),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("ip_address", sa.String(length=45), nullable=True),
        sa.Column("user_agent", sa.String(length=255), nullable=True),
        sa.Column("details", sa.String(length=500), nullable=True),
        sa.Column("created_at", sa.DateTime(), nullable=False),
    )
    op.create_index("ix_activity_log_event_type", "activity_log", ["event_type"])
    op.create_index("ix_activity_log_username_typed", "activity_log", ["username_typed"])
    op.create_index("ix_activity_log_user_id", "activity_log", ["user_id"])
    op.create_index("ix_activity_log_ip_address", "activity_log", ["ip_address"])
    op.create_index("ix_activity_log_created_at", "activity_log", ["created_at"])
    op.create_index(
        "ix_activity_log_type_created", "activity_log", ["event_type", "created_at"]
    )
    op.create_index(
        "ix_activity_log_ip_created", "activity_log", ["ip_address", "created_at"]
    )

    # --- otp_codes (handout §6) --------------------------------------
    op.create_table(
        "otp_codes",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("code_hash", sa.String(length=255), nullable=False),
        sa.Column("purpose", sa.String(length=20), nullable=False),
        sa.Column("target", sa.String(length=255), nullable=False),
        sa.Column("user_id", sa.Integer(), sa.ForeignKey("users.id"), nullable=True),
        sa.Column("expires_at", sa.DateTime(), nullable=False),
        sa.Column("attempts", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("used_at", sa.DateTime(), nullable=True),
        sa.Column("created_at", sa.DateTime(), nullable=False),
    )
    op.create_index("ix_otp_codes_purpose", "otp_codes", ["purpose"])
    op.create_index("ix_otp_codes_target", "otp_codes", ["target"])
    op.create_index("ix_otp_codes_user_id", "otp_codes", ["user_id"])
    op.create_index("ix_otp_codes_expires_at", "otp_codes", ["expires_at"])
    op.create_index("ix_otp_codes_created_at", "otp_codes", ["created_at"])
    op.create_index(
        "ix_otp_codes_purpose_target", "otp_codes", ["purpose", "target"]
    )

    # --- login_attempts (handout §8.3) ------------------------------
    op.create_table(
        "login_attempts",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("username", sa.String(length=120), nullable=False),
        sa.Column("failures", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("locked_until", sa.DateTime(), nullable=True),
        sa.Column("last_ip", sa.String(length=45), nullable=True),
        sa.Column("updated_at", sa.DateTime(), nullable=False),
    )
    op.create_index("ix_login_attempts_username", "login_attempts", ["username"])

    # --- security_answers (handout §5) -------------------------------
    op.create_table(
        "security_answers",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column(
            "user_id",
            sa.Integer(),
            sa.ForeignKey("users.id"),
            nullable=False,
        ),
        sa.Column("question_number", sa.Integer(), nullable=False),
        sa.Column("answer_hash", sa.String(length=255), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.UniqueConstraint(
            "user_id", "question_number", name="uq_answer_user_question"
        ),
    )
    op.create_index("ix_security_answers_user_id", "security_answers", ["user_id"])

    # --- password_history (handout §11) -----------------------------
    op.create_table(
        "password_history",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column(
            "user_id",
            sa.Integer(),
            sa.ForeignKey("users.id"),
            nullable=False,
        ),
        sa.Column("password_hash", sa.String(length=255), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
    )
    op.create_index("ix_password_history_user_id", "password_history", ["user_id"])
    op.create_index("ix_password_history_created_at", "password_history", ["created_at"])

    # --- ip_blocks (protection 5) -----------------------------------
    op.create_table(
        "ip_blocks",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("ip_address", sa.String(length=45), nullable=False, unique=True),
        sa.Column("failures", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("blocked_until", sa.DateTime(), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
    )
    op.create_index("ix_ip_blocks_blocked_until", "ip_blocks", ["blocked_until"])

    # --- security_flags (handout §14) -------------------------------
    op.create_table(
        "security_flags",
        sa.Column("id", sa.Integer(), primary_key=True),
        sa.Column("pattern", sa.String(length=40), nullable=False),
        sa.Column("severity", sa.String(length=10), nullable=False, server_default="MED"),
        sa.Column("target", sa.String(length=120), nullable=False),
        sa.Column("summary", sa.String(length=255), nullable=True),
        sa.Column("details", sa.String(length=500), nullable=True),
        sa.Column("flag_date", sa.DateTime(), nullable=False),
        sa.Column("created_at", sa.DateTime(), nullable=False),
        sa.UniqueConstraint(
            "pattern", "target", "flag_date", name="uq_flag_pattern_target_day"
        ),
    )
    op.create_index("ix_security_flags_pattern", "security_flags", ["pattern"])
    op.create_index("ix_security_flags_target", "security_flags", ["target"])
    op.create_index("ix_security_flags_flag_date", "security_flags", ["flag_date"])


def downgrade() -> None:
    op.drop_table("security_flags")
    op.drop_table("ip_blocks")
    op.drop_table("password_history")
    op.drop_table("security_answers")
    op.drop_table("login_attempts")
    op.drop_table("otp_codes")
    op.drop_table("activity_log")

    op.drop_index("ix_users_phone_index", table_name="users")
    op.drop_index("ix_users_username", table_name="users")
    op.drop_index("ix_users_id_number", table_name="users")
    for column in (
        "phone_ciphertext",
        "phone_index",
        "email_verified_at",
        "privacy_consent_at",
        "delivery_landmark",
        "allergies",
        "cuisine_preference",
        "zip_code",
        "address_country",
        "address_province",
        "address_city",
        "address_barangay",
        "purok_street",
        "age",
        "birthdate",
        "name_extension",
        "last_name",
        "middle_name",
        "first_name",
        "username",
        "id_number",
    ):
        op.drop_column("users", column)
