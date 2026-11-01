"""Sensitive-action audit trail.

Written in the same transaction as the change it describes; the caller
commits. Never store secrets or full request bodies here.
"""
from __future__ import annotations

from sqlalchemy.orm import Session

from ..db.models import AuditLog


def record(
    db: Session,
    *,
    actor_user_id: int | None,
    action: str,
    resource_type: str | None = None,
    resource_id: int | str | None = None,
    detail: str | None = None,
) -> None:
    db.add(
        AuditLog(
            actor_user_id=actor_user_id,
            action=action,
            resource_type=resource_type,
            resource_id=str(resource_id) if resource_id is not None else None,
            detail=(detail or "")[:500] or None,
        )
    )
