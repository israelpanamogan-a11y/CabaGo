"""P6 hardening tests: production config fail-fast guard."""
from __future__ import annotations

import pytest
from pydantic import ValidationError

from api.core.config import Settings

STRONG_SECRET = "s3cret-rotated-2026-" + "a" * 32  # 40+ chars


def _production(**overrides) -> Settings:
    base = {
        "env": "production",
        "jwt_secret_key": STRONG_SECRET,
        "cors_origins": "https://cabago.example",
        "public_base_url": "https://cabago.example",
    }
    base.update(overrides)
    return Settings(**base)


def test_production_accepts_hardened_config():
    settings = _production()
    assert settings.is_production
    assert settings.docs_url is None
    assert settings.cors_origin_regex is None  # explicit origins only


def test_production_rejects_dev_secret():
    with pytest.raises(ValidationError) as exc:
        _production(jwt_secret_key="dev-jwt-secret-change-me")
    assert "JWT_SECRET_KEY" in str(exc.value)


def test_production_rejects_short_secret():
    with pytest.raises(ValidationError):
        _production(jwt_secret_key="short")


def test_production_rejects_cors_wildcard():
    with pytest.raises(ValidationError) as exc:
        _production(cors_origins="*")
    assert "CORS_ORIGINS" in str(exc.value)


def test_production_rejects_plain_http_public_url():
    with pytest.raises(ValidationError) as exc:
        _production(public_base_url="http://cabago.example")
    assert "PUBLIC_BASE_URL" in str(exc.value)


def test_development_keeps_forgiving_defaults():
    # The dev defaults must still boot (this suite depends on it).
    settings = Settings(env="development")
    assert settings.docs_url == "/docs"
    assert settings.cors_origin_regex is not None
