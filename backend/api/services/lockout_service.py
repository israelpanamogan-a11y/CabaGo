"""Progressive lockout and IP blocking (handout §8.3, §12 protection 5).

Two independent defences:

**Per account** - consecutive failures move the account through three
lockout tiers. The countdown is stored on the server, so reloading the
page or clearing cookies cannot shorten it (handout §8.3: "The lockout
lives on the server").

    tier 1 - 3 failures  - locked 21 seconds  (15 + D1)
    tier 2 - 6 failures  - locked 42 seconds  (30 + 2 x D1)
    tier 3 - 9 failures  - locked 84 seconds  (60 + 4 x D1)

**Per IP** - too many failures from one machine, across *any* accounts,
inside ten minutes blocks that IP for ten minutes (seeded threshold:
8 + D2 = 12 failures).

A successful log-in resets the account counter.
"""
from __future__ import annotations

from datetime import timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.seed_values import (
    IP_BLOCK_MINUTES,
    IP_BLOCK_THRESHOLD,
    IP_BLOCK_WINDOW_MINUTES,
    LOCKOUT_TIER_FAILURES,
    LOCKOUT_TIER_SECONDS,
)
from ..db.base import utcnow
from ..db.models import IpBlock, LoginAttempt

#: Event type logged when each tier is reached.
TIER_EVENTS = ("LOCKOUT_TIER_1", "LOCKOUT_TIER_2", "LOCKOUT_TIER_3")


def _tier_for(failures: int) -> tuple[int, int] | None:
    """Return ``(tier_number, seconds)`` when the count hits a tier step.

    The lock is applied at exactly the seeded steps (3, 6, 9, ...), so the
    ladder escalates: 3 -> 21 s, 6 -> 42 s, 9 (and every 3 after) -> 84 s.
    Counts in between (4, 5, 7, 8, ...) do NOT re-lock - that is what makes
    each round take a full 3 fresh failures.
    """
    step = LOCKOUT_TIER_FAILURES[0]  # 3
    if failures < step or failures % step != 0:
        return None
    index = min(failures // step, len(LOCKOUT_TIER_SECONDS))
    return index, LOCKOUT_TIER_SECONDS[index - 1]


def attempts_allowed() -> int:
    """Wrong passwords allowed before the next lockout tier.

    The seeded ladder locks at 3 / 6 / 9 failures, so every round gives
    the customer three fresh tries. The client never computes this number;
    it is returned by the API with each rejection.
    """
    return LOCKOUT_TIER_FAILURES[0]


def attempts_remaining(failures: int) -> int:
    """How many more wrong passwords fit before the next lock.

    Examples with the seeded three-attempt rounds::

        failures=1 -> 2 remaining
        failures=2 -> 1 remaining
        failures=3 -> 3 remaining (the lock just expired; next tier is 6)
        failures=4 -> 2 remaining
    """
    step = attempts_allowed()
    if failures <= 0:
        return step
    remainder = failures % step
    return step if remainder == 0 else step - remainder


def get_attempt(db: Session, username: str) -> LoginAttempt | None:
    return db.scalar(select(LoginAttempt).where(LoginAttempt.username == username))


def is_locked(db: Session, username: str) -> tuple[bool, int]:
    """Is the account locked right now? ``(locked, seconds_remaining)``."""
    row = get_attempt(db, username)
    if row is None or row.locked_until is None:
        return False, 0
    remaining = (row.locked_until - utcnow()).total_seconds()
    if remaining <= 0:
        # The lock served its time. The consecutive-failure counter is KEPT
        # so the ladder can escalate: 3 -> 21 s, 6 -> 42 s, 9 -> 84 s.
        row.locked_until = None
        db.commit()
        return False, 0
    return True, int(remaining) + 1


def register_failure(
    db: Session,
    username: str,
    ip_address: str | None = None,
) -> tuple[int, str | None]:
    """Count one failed attempt.

    Returns ``(failures, tier_event)`` where ``tier_event`` is the
    event type to log when a lockout tier is reached this time.
    """
    row = get_attempt(db, username)
    if row is None:
        row = LoginAttempt(username=username, failures=0)
        db.add(row)
    row.failures = (row.failures or 0) + 1
    row.last_ip = ip_address
    row.updated_at = utcnow()

    tier = _tier_for(row.failures)
    event = None
    if tier:
        tier_number, seconds = tier
        row.locked_until = utcnow() + timedelta(seconds=seconds)
        event = TIER_EVENTS[tier_number - 1]
    db.commit()
    return row.failures, event


def reset_failures(db: Session, username: str) -> None:
    """A successful log-in clears the counter and any lock."""
    row = get_attempt(db, username)
    if row is None:
        return
    row.failures = 0
    row.locked_until = None
    row.updated_at = utcnow()
    db.commit()


# ---------------------------------------------------------------------
# IP blocking (protection 5)
# ---------------------------------------------------------------------
def ip_blocked(db: Session, ip_address: str | None) -> tuple[bool, int]:
    """Is this IP blocked right now? ``(blocked, seconds_remaining)``.

    The row is kept even when the block has expired - the failure
    counter is reset by ``register_ip_failure`` when the ten-minute
    window passes, and deleting it here would wipe the counter.
    """
    if not ip_address:
        return False, 0
    row = db.scalar(select(IpBlock).where(IpBlock.ip_address == ip_address))
    if row is None:
        return False, 0
    remaining = (row.blocked_until - utcnow()).total_seconds()
    if remaining <= 0:
        return False, 0
    return True, int(remaining) + 1


def register_ip_failure(
    db: Session, ip_address: str | None
) -> tuple[int, bool]:
    """Count a failure for this IP. Returns ``(failures, newly_blocked)``.

    The counter only counts failures inside the ten-minute window, and
    the IP is only *blocked* once it reaches the seeded threshold - a
    single mistake must not lock anybody out.
    """
    if not ip_address:
        return 0, False
    now = utcnow()
    window_start = now - timedelta(minutes=IP_BLOCK_WINDOW_MINUTES)
    row = db.scalar(select(IpBlock).where(IpBlock.ip_address == ip_address))
    if row is None:
        row = IpBlock(
            ip_address=ip_address,
            failures=0,
            blocked_until=now,
            created_at=now,
        )
        db.add(row)
    elif row.created_at < window_start:
        # The previous window has expired - start counting again.
        row.failures = 0
    row.failures = (row.failures or 0) + 1
    row.created_at = now
    newly_blocked = row.failures >= IP_BLOCK_THRESHOLD
    # Only a blocked IP gets a future `blocked_until`; everyone else is
    # "not blocked" (an expiry in the past).
    row.blocked_until = (
        now + timedelta(minutes=IP_BLOCK_MINUTES) if newly_blocked else now
    )
    db.commit()
    return row.failures, newly_blocked


def raise_if_ip_blocked(db: Session, ip_address: str | None) -> None:
    """Raise a 429 when the caller's IP is blocked."""
    blocked, remaining = ip_blocked(db, ip_address)
    if blocked:
        raise ApiError(
            429,
            f"Too many failed attempts from this network. Try again in {remaining} seconds.",
            code="IP_BLOCKED",
        )


def raise_if_locked(db: Session, username: str) -> None:
    """Raise a 429 while the account is inside a lockout tier."""
    locked, remaining = is_locked(db, username)
    if locked:
        raise ApiError(
            429,
            f"Account locked. Try again in {remaining} seconds.",
            code="ACCOUNT_LOCKED",
            errors={"retry_after_seconds": [str(remaining)]},
        )
