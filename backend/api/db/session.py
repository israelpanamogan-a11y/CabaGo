"""Engine + session factory + FastAPI dependency."""
from __future__ import annotations

from collections.abc import Generator

from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker

from ..core.config import get_settings

settings = get_settings()


def _normalized_url(url: str) -> str:
    """Pin the psycopg2 driver for plain postgresql:// URLs."""
    if url.startswith("postgresql://"):
        return url.replace("postgresql://", "postgresql+psycopg2://", 1)
    return url


engine = create_engine(
    _normalized_url(settings.database_url),
    pool_pre_ping=True,
    pool_recycle=settings.db_pool_recycle,
    future=True,
)

SessionLocal = sessionmaker(
    bind=engine,
    autoflush=False,
    autocommit=False,
    expire_on_commit=False,
    future=True,
)


def get_db() -> Generator[Session, None, None]:
    """One session per request; always closed."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
