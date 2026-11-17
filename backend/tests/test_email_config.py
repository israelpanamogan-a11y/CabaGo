"""SMTP settings come from Settings (which reads backend/.env), not
os.environ. Nothing copies .env into the process environment, so reading
`os.getenv("SMTP_HOST")` would silently never find a configured server."""

from __future__ import annotations

from api.core.config import Settings
from api.services import email_service


def _configured(**overrides) -> Settings:
    base = dict(
        _env_file=None,
        env="development",
        smtp_host="smtp.example.com",
        smtp_user="bot@example.com",
        smtp_password="secret",
    )
    base.update(overrides)
    return Settings(**base)


def test_no_smtp_uses_outbox_and_exposes_dev_codes(monkeypatch):
    monkeypatch.setattr(
        email_service, "get_settings", lambda: Settings(_env_file=None)
    )
    assert email_service.smtp_configured() is False
    assert email_service.expose_codes() is True


def test_configured_smtp_sends_for_real_and_hides_dev_codes(monkeypatch):
    monkeypatch.setattr(email_service, "get_settings", _configured)
    assert email_service.smtp_configured() is True
    assert email_service.expose_codes() is False


def test_partial_smtp_is_not_configured(monkeypatch):
    monkeypatch.setattr(
        email_service,
        "get_settings",
        lambda: _configured(smtp_password=""),
    )
    assert email_service.smtp_configured() is False