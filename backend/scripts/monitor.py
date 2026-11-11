"""IT 107 monitoring script (handout §14).

Reads the last 24 hours of the activity log, looks for four attack
patterns and writes the findings to ``security_flags`` (one row per
pattern + target per day - never a duplicate).

Run it from the command line:

    python scripts/monitor.py

Patterns detected
-----------------
1. IP over threshold   - one IP at or above the seeded threshold (12)
                         failures, across any usernames.
2. Account targeted    - one username with failures from 3 or more
                         different IPs.
3. OTP guessing        - 5 or more OTP_FAILED for one account inside
                         10 minutes.
4. Off-hours log-in    - a LOGIN_SUCCESS between 12:00 AM and 5:00 AM
                         Philippine time.

The script is NOT reachable from the browser: it lives outside the API's
routing (backend/scripts/), it is a command-line program, and the API
never mounts it as a route.

Design Decisions note (handout §14.2): in production this would be run
every 15 minutes by Windows Task Scheduler or cron. On the demo laptop it
is run by hand, which is what the handout expects.
"""
from __future__ import annotations

import os
import sys
from collections import defaultdict
from datetime import datetime, timedelta, timezone

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from sqlalchemy import select  # noqa: E402

from api.core.seed_values import IP_BLOCK_THRESHOLD, STUDENT_NUMBER  # noqa: E402
from api.db.base import utcnow  # noqa: E402
from api.db.models import ActivityLog, SecurityFlag  # noqa: E402
from api.db.session import SessionLocal  # noqa: E402
from api.services import activity_log  # noqa: E402

#: Philippine time is UTC+8, no daylight saving.
PHT = timezone(timedelta(hours=8))

PATTERN_IP_OVER_THRESHOLD = "IP over threshold"
PATTERN_ACCOUNT_TARGETED = "Account targeted"
PATTERN_OTP_GUESSING = "OTP guessing"
PATTERN_OFF_HOURS_LOGIN = "Off-hours log-in"

#: An account under attack from this many different IPs.
TARGETED_IP_COUNT = 3
#: OTP failures for one account inside this window.
OTP_GUESSING_WINDOW = timedelta(minutes=10)
OTP_GUESSING_THRESHOLD = 5


def _philippine(dt: datetime) -> datetime:
    """Naive UTC -> aware Philippine time."""
    return dt.replace(tzinfo=timezone.utc).astimezone(PHT)


def scan(db) -> list[dict]:
    """Find every pattern in the last 24 hours."""
    since = utcnow() - timedelta(hours=24)
    rows = db.execute(
        select(ActivityLog).where(ActivityLog.created_at >= since)
    ).scalars().all()

    failures = [r for r in rows if r.event_type == activity_log.LOGIN_FAILED]
    otp_failures = [r for r in rows if r.event_type == activity_log.OTP_FAILED]
    logins = [r for r in rows if r.event_type == activity_log.LOGIN_SUCCESS]

    findings: list[dict] = []

    # 1. IP over threshold (across any usernames).
    per_ip = defaultdict(int)
    ips_for_user = defaultdict(set)
    for row in failures:
        if not row.ip_address:
            continue
        per_ip[row.ip_address] += 1
        if row.username_typed:
            ips_for_user[row.username_typed].add(row.ip_address)
    for ip, count in per_ip.items():
        if count >= IP_BLOCK_THRESHOLD:
            findings.append(
                {
                    "pattern": PATTERN_IP_OVER_THRESHOLD,
                    "severity": "HIGH",
                    "target": ip,
                    "summary": f"{ip} - {count} failures, "
                    f"{len(ips_for_user)} usernames",
                    "details": f"threshold={IP_BLOCK_THRESHOLD}",
                }
            )

    # 2. Account targeted - failures from 3+ different IPs.
    failures_per_user = defaultdict(int)
    for row in failures:
        if row.username_typed:
            failures_per_user[row.username_typed] += 1
    for username, count in failures_per_user.items():
        distinct = len(ips_for_user.get(username, set()))
        if distinct >= TARGETED_IP_COUNT:
            findings.append(
                {
                    "pattern": PATTERN_ACCOUNT_TARGETED,
                    "severity": "MED",
                    "target": username,
                    "summary": f"{username} - failures from {distinct} IPs",
                    "details": f"failures={count}",
                }
            )

    # 3. OTP guessing - 5+ wrong codes for one account in 10 minutes.
    otp_per_user = defaultdict(list)
    for row in otp_failures:
        if row.username_typed:
            otp_per_user[row.username_typed].append(row.created_at)
    for username, stamps in otp_per_user.items():
        stamps.sort()
        window_start = stamps[0] - OTP_GUESSING_WINDOW
        count = len([s for s in stamps if s <= window_start + OTP_GUESSING_WINDOW])
        if count >= OTP_GUESSING_THRESHOLD:
            findings.append(
                {
                    "pattern": PATTERN_OTP_GUESSING,
                    "severity": "MED",
                    "target": username,
                    "summary": f"{username} - {count} wrong OTPs in 10 min",
                    "details": f"window={OTP_GUESSING_WINDOW}",
                }
            )

    # 4. Off-hours log-in (12:00 AM - 5:00 AM Philippine time).
    for row in logins:
        local = _philippine(row.created_at)
        if local.hour < 5:
            findings.append(
                {
                    "pattern": PATTERN_OFF_HOURS_LOGIN,
                    "severity": "LOW",
                    "target": row.username_typed or f"user-{row.user_id}",
                    "summary": f"log-in at {local.strftime('%H:%M')} PHT",
                    "details": row.ip_address or "",
                }
            )

    return findings


def write_flags(db, findings: list[dict]) -> tuple[int, int]:
    """Insert the findings. Returns ``(written, already_flagged_today)``."""
    today = utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    written = 0
    duplicate = 0
    for finding in findings:
        existing = db.scalar(
            select(SecurityFlag).where(
                SecurityFlag.pattern == finding["pattern"],
                SecurityFlag.target == finding["target"],
                SecurityFlag.flag_date == today,
            )
        )
        if existing is not None:
            duplicate += 1
            continue
        db.add(
            SecurityFlag(
                pattern=finding["pattern"],
                severity=finding["severity"],
                target=finding["target"][:120],
                summary=finding["summary"][:255],
                details=finding["details"][:500],
                flag_date=today,
            )
        )
        written += 1
    if written:
        db.commit()
    return written, duplicate


def main() -> int:
    db = SessionLocal()
    try:
        rows = db.execute(
            select(ActivityLog.id).where(
                ActivityLog.created_at >= utcnow() - timedelta(hours=24)
            )
        ).all()
        findings = scan(db)
        written, duplicate = write_flags(db, findings)

        stamp = _philippine(utcnow()).strftime("%Y-%m-%d %H:%M PHT")
        print("IT 107 Monitoring Report - " + stamp)
        print(f"Student number: {STUDENT_NUMBER}")
        print(f"Scanned: {len(rows)} events (last 24 hours)")
        if not findings:
            print("No attack patterns detected.")
        else:
            for finding in findings:
                print(
                    f"[{finding['severity']:<4}] {finding['pattern']:<22} "
                    f"{finding['target']}  {finding['summary']}"
                )
        print(f"New flags written: {written}")
        print(f"Already flagged today: {duplicate}")
        return 0
    finally:
        db.close()


if __name__ == "__main__":
    raise SystemExit(main())
