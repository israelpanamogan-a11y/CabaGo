"""Deliver OTP emails without making the HTTP request wait for SMTP.

A Gmail round trip takes a few seconds, and the customer should get the
"code sent" screen immediately. FastAPI's ``BackgroundTasks`` runs the
delivery after the response has been written.

The plain code is passed to the worker as a string argument; it is never
stored, logged or returned to the client. The ``OTP_SENT`` activity row is
still written by the request itself (it describes the request), while a
genuine delivery failure is recorded by the worker as ``OTP_FAILED``.
"""
from __future__ import annotations

import logging

from fastapi import BackgroundTasks
from sqlalchemy.engine import Engine
from sqlalchemy.orm import Session

from . import activity_log, email_service

logger = logging.getLogger("cabago.otp")


def deliver_otp_email(
    bind: Engine,
    to_address: str,
    code: str,
    purpose: str,
    user_id: int | None = None,
) -> None:
    """Send the mail; record a failure in the activity log.

    ``bind`` is the engine of the request that queued this job, so tests
    (in-memory SQLite) and production (PostgreSQL) both write to the same
    database without a second global session factory.
    """
    sent = email_service.send_otp_email(to_address, code, purpose)

    # No SMTP configured is the normal laptop case: the message went to
    # backend/outbox/ on purpose, so it is not a failure.
    if sent or not email_service.smtp_configured():
        return

    logger.warning("OTP email failed for purpose=%s", purpose)
    if bind is None:                      # pragma: no cover - defensive
        return
    with Session(bind=bind) as log_db:
        activity_log.record(
            log_db,
            activity_log.OTP_FAILED,
            user_id=user_id,
            details=f"purpose={purpose} email send failed",
        )
        log_db.commit()


def queue_otp_email(
    background: BackgroundTasks | None,
    db: Session,
    *,
    to_address: str,
    code: str,
    purpose: str,
    user_id: int | None = None,
) -> None:
    """Send now (scripts, tests) or after the response (web requests)."""
    bind = db.get_bind()
    if background is None:
        deliver_otp_email(bind, to_address, code, purpose, user_id)
        return
    background.add_task(deliver_otp_email, bind, to_address, code, purpose, user_id)
