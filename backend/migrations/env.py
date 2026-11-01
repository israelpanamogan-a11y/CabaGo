"""Alembic environment for the CabaGo FastAPI backend.

This is a plain Alembic environment - it does not import Flask or
Flask-Migrate. The database URL comes from ``backend/.env``
(``DATABASE_URL``) via the application settings, unless it is overridden:

* ``alembic.ini`` ``sqlalchemy.url`` (empty by default), or
* ``alembic -x db_url=...`` on the command line.
"""
from __future__ import annotations

import logging
import sys
from logging.config import fileConfig
from pathlib import Path

from alembic import context
from sqlalchemy import create_engine, pool

# Make sure `api` is importable no matter where Alembic is invoked from.
BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from api.core.config import get_settings  # noqa: E402
from api.db import models  # noqa: E402,F401  (registers every table on Base)
from api.db.base import Base  # noqa: E402

config = context.config

if config.config_file_name is not None:
    fileConfig(config.config_file_name, disable_existing_loggers=False)

logger = logging.getLogger("alembic.env")

target_metadata = Base.metadata


def _database_url() -> str:
    """Resolve the database URL: -x db_url > alembic.ini > .env settings."""
    url = context.get_x_argument(as_dictionary=True).get("db_url")
    if not url:
        url = config.get_main_option("sqlalchemy.url") or ""
    if not url:
        url = get_settings().database_url
    # Pin the psycopg2 driver for plain postgresql:// URLs.
    if url.startswith("postgresql://"):
        url = url.replace("postgresql://", "postgresql+psycopg2://", 1)
    return url


def run_migrations_offline() -> None:
    """Generate SQL instead of touching the database (``alembic upgrade --sql``)."""
    context.configure(
        url=_database_url(),
        target_metadata=target_metadata,
        literal_binds=True,
        compare_type=True,
        dialect_opts={"paramstyle": "named"},
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    """Apply migrations against a live database connection."""

    def process_revision_directives(context, revision, directives):
        # Skip writing an empty revision when autogenerate finds no changes.
        if getattr(config.cmd_opts, "autogenerate", False):
            script = directives[0]
            if script.upgrade_ops.is_empty():
                directives[:] = []
                logger.info("No changes in schema detected.")

    connectable = create_engine(_database_url(), poolclass=pool.NullPool, future=True)

    with connectable.connect() as connection:
        context.configure(
            connection=connection,
            target_metadata=target_metadata,
            compare_type=True,
            compare_server_default=True,
            process_revision_directives=process_revision_directives,
        )
        with context.begin_transaction():
            context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
