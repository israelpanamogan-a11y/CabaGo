"""In-app notification inbox: list, unread count, mark read."""
from __future__ import annotations

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ..db.models import User
from ..db.session import get_db
from ..dependencies import get_current_user
from ..schemas import APIModel
from ..services import notification_service

router = APIRouter(prefix="/notifications", tags=["notifications"])


class NotificationReadRequest(APIModel):
    is_read: bool = True


@router.get("")
def list_notifications(
    unread_only: bool = Query(default=False),
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    items = notification_service.list_for(db, user, unread_only=unread_only)
    return {
        "items": [
            notification_service.serialize_notification(n) for n in items
        ],
        "unread": notification_service.unread_count(db, user),
    }


@router.get("/unread-count")
def unread_count(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return {"unread": notification_service.unread_count(db, user)}


@router.post("/{notification_id}/read")
def mark_read(
    notification_id: int,
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    notification = notification_service.mark_read(db, user, notification_id)
    return {
        "notification": notification_service.serialize_notification(notification)
    }


@router.post("/read-all")
def mark_all_read(
    user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    marked = notification_service.mark_all_read(db, user)
    return {"success": True, "marked": marked}
