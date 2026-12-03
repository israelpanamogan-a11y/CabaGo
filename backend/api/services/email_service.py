"""Outgoing email for OTPs and security alerts (handout §6.3, §9).

Uses SMTP with an App Password. When no SMTP host is configured (the
usual case on a laptop without mail set up) the message is written to the
log and to ``backend/outbox/`` instead, so the demo still shows the
email content and nothing crashes.

Handout §6.3 - every email states:

* the system name and the purpose ("Your log-in code", "Verify your
  account", "Password reset code")
* the 6-digit code and the time it expires
* "If you did not request this code, ignore this email and consider
  changing your password."
* never the password, never a link that logs the user in directly
"""
from __future__ import annotations

import logging
import smtplib
import time
from datetime import datetime, timedelta, timezone
from email.message import EmailMessage
from pathlib import Path

from ..core.config import get_settings
from ..core.seed_values import OTP_EXPIRY_MINUTES, STUDENT_NUMBER

logger = logging.getLogger("cabago.email")

SYSTEM_NAME = "CabaGo"
OUTBOX = Path(__file__).resolve().parents[2] / "outbox"

#: SMTP retries. A dropped connection ("Connection unexpectedly closed")
#: must not silently lose an OTP to the outbox - try a few times first.
SMTP_MAX_ATTEMPTS = 3
SMTP_RETRY_SECONDS = 1.0

#: The exact sentence the handout requires in every code email.
IGNORE_LINE = (
    "If you did not request this code, ignore this email and consider "
    "changing your password."
)


def _smtp_config() -> dict[str, str | int | None]:
    # Read through Settings, not os.getenv: pydantic loads backend/.env and
    # nothing copies those keys into os.environ.
    settings = get_settings()
    return {
        "host": settings.smtp_host,
        "port": settings.smtp_port,
        "user": settings.smtp_user,
        "password": settings.smtp_password,
        "from": settings.smtp_from or settings.smtp_user,
    }


def smtp_configured() -> bool:
    config = _smtp_config()
    return bool(config["host"] and config["user"] and config["password"])


def expose_codes() -> bool:
    """Should the OTP be echoed back to the client?

    Only in development, and only when no SMTP server is configured - so
    the demo works on a laptop with no mail account, without ever
    weakening a production deployment. In production the code only ever
    travels by email.
    """
    if smtp_configured():
        return False
    return not get_settings().is_production


def send(
    to_address: str,
    subject: str,
    body: str,
    html_body: str | None = None,
) -> bool:
    """Send one email. Returns True when it really went out.

    ``body`` is the plain-text version (always present, so old mail clients
    and screen readers get something useful). ``html_body`` is optional and
    becomes the second alternative of a multipart message.

    A failure is never fatal: the OTP flow still works, the message is
    simply recorded in the log and the outbox folder.
    """
    config = _smtp_config()
    if not smtp_configured():
        _write_to_outbox(to_address, subject, body)
        logger.info("email (not sent, no SMTP configured) to=%s subject=%s", to_address, subject)
        return False

    message = EmailMessage()
    message["From"] = config["from"]
    message["To"] = to_address
    message["Subject"] = subject
    message.set_content(body)
    if html_body:
        # multipart/alternative: text first, HTML second - the client picks.
        message.add_alternative(html_body, subtype="html")

    # SMTP can drop a connection ("Connection unexpectedly closed") when
    # the provider is briefly busy or throttling. Retry a couple of times
    # so a transient hiccup does not silently lose the code to the outbox.
    last_error: Exception | None = None
    for attempt in range(1, SMTP_MAX_ATTEMPTS + 1):
        try:
            with smtplib.SMTP(config["host"], int(config["port"]), timeout=15) as smtp:
                smtp.ehlo()
                try:
                    smtp.starttls()
                    smtp.ehlo()
                except smtplib.SMTPException:
                    pass  # already TLS (port 465 style)
                smtp.login(config["user"], config["password"])
                smtp.send_message(message)
            logger.info("email sent to=%s subject=%s", to_address, subject)
            return True
        except Exception as exc:  # pragma: no cover - network failure
            last_error = exc
            logger.warning(
                "email attempt %d/%d failed to=%s subject=%s: %s",
                attempt, SMTP_MAX_ATTEMPTS, to_address, subject, exc,
            )
            if attempt < SMTP_MAX_ATTEMPTS:
                time.sleep(SMTP_RETRY_SECONDS * attempt)

    logger.warning(
        "email failed to=%s subject=%s: %s", to_address, subject, last_error
    )
    _write_to_outbox(to_address, subject, body)
    return False


def _write_to_outbox(to_address: str, subject: str, body: str) -> None:
    """Keep a copy so the demo can open "the inbox" on the laptop."""
    try:
        OUTBOX.mkdir(parents=True, exist_ok=True)
        safe = "".join(ch for ch in to_address if ch.isalnum() or ch in "._-")
        path = OUTBOX / f"{safe or 'unknown'}__{subject.replace(' ', '_')[:40]}.txt"
        path.write_text(
            f"To: {to_address}\nSubject: {subject}\n\n{body}\n", encoding="utf-8"
        )
    except Exception:  # pragma: no cover
        pass


# ---------------------------------------------------------------------
# The three OTP emails (handout §6.1, §6.3)
# ---------------------------------------------------------------------
OTP_SUBJECTS = {
    "register": "Verify your account",
    "login": "Your log-in code",
    "reset": "Password reset code",
}

OTP_LABELS = {
    "register": "verification code",
    "login": "log-in code",
    "reset": "password reset code",
}


def otp_subject(purpose: str) -> str:
    """Subject AND heading, chosen by purpose."""
    return OTP_SUBJECTS.get(purpose, "Your verification code")


def otp_expiry_text() -> str:
    """The exact clock time the code stops working (Philippine time).

    Handout §6.3 asks for the expiry time, not only "in N minutes", so the
    reader can see it at a glance without doing arithmetic. The Philippines
    is UTC+8 all year, so a fixed offset is exact and needs no time-zone
    database (Windows Python does not ship one).
    """
    expires = datetime.now(timezone.utc) + timedelta(
        hours=8, minutes=OTP_EXPIRY_MINUTES
    )
    hour12 = expires.hour % 12 or 12
    meridiem = "AM" if expires.hour < 12 else "PM"
    return (
        f"{expires.strftime('%B')} {expires.day}, {expires.year} at "
        f"{hour12}:{expires.minute:02d} {meridiem}"
    )


def otp_bodies(purpose: str, code: str) -> tuple[str, str]:
    """Return ``(plain_text, html)`` for one code email.

    Both versions carry the same facts: system name, the code, the exact
    expiry time, and the ignore line required by the handout.
    """
    heading = otp_subject(purpose)
    label = OTP_LABELS.get(purpose, "verification code")
    expires = otp_expiry_text()

    text = (
        f"Hello from {SYSTEM_NAME},\n\n"
        f"{heading}\n\n"
        f"Your {label} is:\n\n"
        f"    {code}\n\n"
        f"It expires in {OTP_EXPIRY_MINUTES} minutes, at {expires}.\n\n"
        f"{IGNORE_LINE}\n\n"
        f"{SYSTEM_NAME} - Cabadbaran City, Agusan del Norte\n"
        f"Student number {STUDENT_NUMBER}\n"
    )

    html_body = f"""\
<div style="font-family:Arial,Helvetica,sans-serif;max-width:520px;margin:auto;color:#1f2430;line-height:1.6">
  <h2 style="margin:0 0 8px">{heading}</h2>
  <p style="margin:0 0 14px">Your {label} for <strong>{SYSTEM_NAME}</strong> is:</p>
  <p style="margin:0 0 16px;font-size:34px;font-weight:bold;letter-spacing:10px;
            background:#fff4ef;border:1px solid #ffd9c7;border-radius:10px;
            padding:14px 18px;display:inline-block">{code}</p>
  <p style="margin:0 0 16px">It expires in {OTP_EXPIRY_MINUTES} minutes, at
     <strong>{expires}</strong> (Philippine time).</p>
  <p style="margin:0 0 16px;color:#6b7280;font-size:13px">{IGNORE_LINE}</p>
  <p style="margin:0;color:#9ca3af;font-size:12px">{SYSTEM_NAME} - Cabadbaran City,
     Agusan del Norte &middot; Student number {STUDENT_NUMBER}</p>
</div>
"""
    return text, html_body


def send_otp_email(to_address: str, code: str, purpose: str) -> bool:
    """One entry point for all three flows: plain text + HTML version."""
    text, html_body = otp_bodies(purpose, code)
    return send(to_address, otp_subject(purpose), text, html_body)


def send_registration_otp(to_address: str, code: str) -> bool:
    return send_otp_email(to_address, code, "register")


def send_login_otp(to_address: str, code: str) -> bool:
    return send_otp_email(to_address, code, "login")


def send_reset_otp(to_address: str, code: str) -> bool:
    return send_otp_email(to_address, code, "reset")


# ---------------------------------------------------------------------
# Security alerts (handout §9)
# ---------------------------------------------------------------------
def send_lockout_alert(
    to_address: str,
    *,
    failures: int,
    tier: int,
    occurred_at: str,
    ip_address: str | None,
    user_agent: str | None,
) -> bool:
    """Warn the owner that somebody is hammering their account (§9.2)."""
    body = (
        f"Hello from {SYSTEM_NAME},\n\n"
        f"We detected {failures} failed sign-in attempts on your account "
        f"(lockout tier {tier}).\n\n"
        f"When: {occurred_at} (Philippine time)\n"
        f"IP address: {ip_address or 'unknown'}\n"
        f"Browser or device: {user_agent or 'unknown'}\n\n"
        "If this was not you, reset your password now:\n"
        "Use the \"Forgot your password?\" link on the sign-in page.\n\n"
        "This email never contains your password.\n\n"
        f"{SYSTEM_NAME} - Cabadbaran City, Agusan del Norte"
    )
    return send(to_address, "Failed sign-in attempts on your account", body)


def send_password_changed_alert(
    to_address: str,
    *,
    occurred_at: str,
    ip_address: str | None,
    user_agent: str | None,
) -> bool:
    """Tell the owner their password changed (§9.2)."""
    body = (
        f"Hello from {SYSTEM_NAME},\n\n"
        "Your password was changed successfully.\n\n"
        f"When: {occurred_at} (Philippine time)\n"
        f"IP address: {ip_address or 'unknown'}\n"
        f"Browser or device: {user_agent or 'unknown'}\n\n"
        "If this was not you, reset your password now:\n"
        "Use the \"Forgot your password?\" link on the sign-in page.\n\n"
        f"{SYSTEM_NAME} - Cabadbaran City, Agusan del Norte"
    )
    return send(to_address, "Your password was changed", body)
