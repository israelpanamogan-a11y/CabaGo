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
from email.message import EmailMessage
from pathlib import Path

from ..core.config import get_settings
from ..core.seed_values import OTP_EXPIRY_MINUTES, STUDENT_NUMBER

logger = logging.getLogger("cabago.email")

SYSTEM_NAME = "CabaGo"
OUTBOX = Path(__file__).resolve().parents[2] / "outbox"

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
) -> bool:
    """Send one email. Returns True when it really went out.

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
        logger.warning("email failed to=%s subject=%s: %s", to_address, subject, exc)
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
# The three OTP emails (handout §6.1)
# ---------------------------------------------------------------------
def _otp_body(purpose_label: str, code: str) -> str:
    return (
        f"Hello from {SYSTEM_NAME},\n\n"
        f"Your {purpose_label} is:\n\n"
        f"    {code}\n\n"
        f"It expires in {OTP_EXPIRY_MINUTES} minutes.\n\n"
        f"{IGNORE_LINE}\n\n"
        f"{SYSTEM_NAME} - Cabadbaran City, Agusan del Norte\n"
        f"Student number {STUDENT_NUMBER}"
    )


def send_registration_otp(to_address: str, code: str) -> bool:
    return send(
        to_address,
        "Verify your account",
        _otp_body("verification code", code),
    )


def send_login_otp(to_address: str, code: str) -> bool:
    return send(to_address, "Your log-in code", _otp_body("log-in code", code))


def send_reset_otp(to_address: str, code: str) -> bool:
    return send(to_address, "Password reset code", _otp_body("password reset code", code))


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
