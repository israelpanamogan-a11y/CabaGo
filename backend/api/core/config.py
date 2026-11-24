"""Validated application settings (pydantic-settings).

Reads `backend/.env`. The shared keys `DATABASE_URL` and `JWT_SECRET_KEY`
keep the same names they had in the original deployment, so existing
environment files continue to work; FastAPI-specific values have their own
names with safe development defaults.
"""
from functools import lru_cache
from pathlib import Path

from pydantic import model_validator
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
    #: bcrypt cost factor. 12 is the safe default; the test suite drops
    #: it to 4 (BCRYPT_ROUNDS) so 114 tests do not spend 15 minutes
    #: hashing passwords.
    bcrypt_rounds: int = 12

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

    # --- email (SMTP) ---------------------------------------------
    # Optional. pydantic reads these straight from backend/.env, which
    # matters because nothing loads .env into os.environ. When host, user
    # and password are all set, codes are mailed for real; otherwise they
    # land in backend/outbox and the dev code panel stays available
    # outside production.
    smtp_host: str | None = None
    smtp_port: int = 587
    smtp_user: str | None = None
    smtp_password: str | None = None
    smtp_from: str | None = None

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
        return r"^https?://(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$"

    @property
    def is_production(self) -> bool:
        return self.env.lower() in ("production", "prod")

    @model_validator(mode="after")
    def production_sanity(self) -> "Settings":
        """Fail fast when ENV=production is misconfigured (P6).

        A production boot with the dev secret, a CORS wildcard, or a
        non-HTTPS public URL would ship a broken/insecure deployment —
        better to crash at startup with a message that says exactly why.
        """
        if not self.is_production:
            return self
        if self.jwt_secret_key in ("", "dev-jwt-secret-change-me") or len(
            self.jwt_secret_key
        ) < 32:
            raise ValueError(
                "ENV=production requires a strong JWT_SECRET_KEY "
                "(32+ characters, not the dev default)."
            )
        if "*" in self.cors_origin_list:
            raise ValueError(
                "ENV=production requires an explicit CORS_ORIGINS list — "
                "wildcards are not allowed."
            )
        if not self.public_base_url.startswith("https://"):
            raise ValueError(
                "ENV=production requires PUBLIC_BASE_URL to start with "
                "https:// (terminate TLS at the reverse proxy)."
            )
        return self

    @property
    def docs_url(self) -> str | None:
        return None if self.is_production else "/docs"

    @property
    def openapi_url(self) -> str | None:
        return None if self.is_production else "/openapi.json"


@lru_cache
def get_settings() -> Settings:
    return Settings()
