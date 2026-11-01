"""Validated application settings (pydantic-settings).

Reads `backend/.env`. The shared keys `DATABASE_URL` and `JWT_SECRET_KEY`
keep the same names they had in the original deployment, so existing
environment files continue to work; FastAPI-specific values have their own
names with safe development defaults.
"""
from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

BACKEND_DIR = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
        case_sensitive=False,
    )

    # --- app ---
    app_name: str = "CabaGo API"
    env: str = "development"
    api_prefix: str = "/api/v1"

    # --- database ---
    database_url: str = (
        "postgresql+psycopg2://postgres:postgres@localhost:5432/cabago_v2"
    )
    db_pool_recycle: int = 280

    # --- auth ---
    jwt_secret_key: str = "dev-jwt-secret-change-me"
    jwt_access_minutes: int = 15
    jwt_refresh_days: int = 30
    jwt_issuer: str = "cabago"
    login_rate_limit_attempts: int = 10
    login_rate_limit_window_seconds: int = 300

    # --- cors ---
    # Comma-separated. Flutter web dev server ports are listed explicitly
    # instead of using "*".
    cors_origins: str = (
        "http://localhost:5077,http://127.0.0.1:5077,"
        "http://localhost:5173,http://127.0.0.1:5173"
    )

    # --- uploads ---
    public_base_url: str = "http://localhost:8000"
    upload_folder: Path = BACKEND_DIR / "uploads"
    upload_max_bytes: int = 5 * 1024 * 1024

    # --- business defaults (DB app_settings wins when present) ---
    service_fee_default: float = 45.00

    # --- maintenance loop ---
    # Background order auto-cancel / rider alert runner. 0 disables it
    # (tests set MAINTENANCE_INTERVAL_SECONDS=0).
    maintenance_interval_seconds: int = 60

    # --- pagination ---
    pagination_default_per_page: int = 20
    pagination_max_per_page: int = 50

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]

    @property
    def cors_origin_regex(self) -> str | None:
        """Extra origin pattern allowed only outside production.

        `flutter run` and other dev servers pick a **random port** on every
        start, so a fixed CORS_ORIGINS list never matches. In development we
        therefore also allow *loopback* origins (localhost / 127.0.0.1 on any
        port), which only ever point at this machine. Production
        (ENV=production) returns None so only the explicit CORS_ORIGINS list
        applies - no wildcards, launch policy stays explicit.
        """
        if self.is_production:
            return None
        return r"^https?://(localhost|127\.0\.0\.1)(:\d+)?$"

    @property
    def is_production(self) -> bool:
        return self.env.lower() in ("production", "prod")

    @property
    def docs_url(self) -> str | None:
        return None if self.is_production else "/docs"

    @property
    def openapi_url(self) -> str | None:
        return None if self.is_production else "/openapi.json"


@lru_cache
def get_settings() -> Settings:
    return Settings()
