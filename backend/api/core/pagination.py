"""Pagination helpers — identical envelope to the original REST API."""
from __future__ import annotations

from fastapi import Query
from sqlalchemy import Select, func, select
from sqlalchemy.orm import Session

from .config import get_settings
from .exceptions import ApiError


def pagination_params(
    page: int = Query(1, ge=1),
    per_page: int | None = Query(None, ge=1),
) -> tuple[int, int]:
    settings = get_settings()
    per_page = per_page or settings.pagination_default_per_page
    if per_page > settings.pagination_max_per_page:
        per_page = settings.pagination_max_per_page
    return page, per_page


def paginate(db: Session, query: Select, serializer, page: int, per_page: int) -> dict:
    total = db.scalar(select(func.count()).select_from(query.subquery())) or 0
    rows = db.scalars(query.offset((page - 1) * per_page).limit(per_page)).all()
    pages = (total + per_page - 1) // per_page
    return {
        "items": [serializer(row) for row in rows],
        "page": page,
        "pages": pages,
        "total": total,
        "per_page": per_page,
    }


def ensure_pagination(page: int, per_page: int) -> tuple[int, int]:
    """Validate manual query values (used when args come from a dict)."""
    if page < 1 or per_page < 1:
        raise ApiError(400, "page and per_page must be positive integers.")
    return page, per_page
