# CabaGo — backend API

JSON API for the CabaGo Flutter app (Cabadbaran City food delivery).

**Stack: FastAPI** (`backend/api/`) with SQLAlchemy 2, Pydantic v2,
JWT access/refresh tokens, plain Alembic migrations and pytest acceptance
tests. The app talks to the same `cabago_v2` PostgreSQL database and bcrypt
hashes that the previous Flask implementation used, so existing accounts and
data keep working.

## Stack

| Concern | Implementation |
|---|---|
| Framework | FastAPI (`api/main.py`), OpenAPI docs at `/docs` (non-production only) |
| Validation | Pydantic v2 request models (`api/schemas.py`) |
| ORM / DB | SQLAlchemy 2 + psycopg2, models in `api/db/models.py` |
| Migrations | Alembic (`alembic upgrade head`, config in `backend/alembic.ini`) |
| Auth | PyJWT — 15 min access token + 30 day refresh token, `role` claim |
| Passwords | bcrypt (existing hashes remain valid) |
| Errors | `{"success": false, "error": {"status", "message", "code?", "errors?"}}` |
| Logging | Structured request logs with `X-Request-ID` (`api/core/logging.py`) |

## Quick start

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt

Copy-Item .env.example .env    # then edit DATABASE_URL / JWT_SECRET_KEY

# apply migrations + seed the demo data (first run only)
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\python.exe seed.py

# run the FastAPI server on :8000
.\.venv\Scripts\python.exe run.py            # reload on
.\.venv\Scripts\python.exe run.py --no-reload
```

- API root: `http://localhost:8000/api/v1`
- Health: `GET http://localhost:8000/api/v1/health`
- Docs: `http://localhost:8000/docs` (disabled when `ENV=production`)

## Tests

The acceptance suite covers the migration plan's §13 criteria, including a
full customer → restaurant → rider → admin order flow. It uses an in-memory
SQLite database, so PostgreSQL does not need to be running.

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest
```

Layout:

| File | Covers |
|---|---|
| `tests/test_auth.py` | register/login/refresh/me, profile edits, rate limiting, role gates |
| `tests/test_catalog_cart.py` | catalog filters, menu visibility, address CRUD/area rules, cart totals, 409 conflict, promo engine |
| `tests/test_orders.py` | idempotent checkout, server pricing/snapshots, ownership isolation, transitions, cancellation, rider flow, reviews, admin |
| `tests/test_e2e.py` | one complete happy-path order across all four roles |

Fixtures (`tests/conftest.py`) build two open restaurants, one closed
restaurant, available/unavailable dishes, deliverable/non-deliverable
barangays, a promo and one account per role.

## Business rules enforced server-side

These are the explicit launch policies (safe defaults while developing):

- **Delivery area**: only Cabadbaran City, validated against the seeded
  `barangays` table with `is_deliverable = true`. Enforced on register
  (optional first address), address create/update and checkout.
- **One restaurant per basket**: `POST /cart/items` from a different
  restaurant returns **409 `CART_RESTAURANT_CONFLICT`** and leaves the
  basket untouched. The client must resend with `"confirm_replace": true`
  (the Flutter app shows a confirmation dialog).
- **Server-side money**: prices, delivery fee, service fee, promo discount
  and totals are always recalculated from the database; client amounts are
  ignored.
- **Payment**: cash on delivery only. Anything else is rejected with
  **400 `PAYMENT_METHOD_UNAVAILABLE`**.
- **Idempotent checkout**: `POST /orders` requires an `Idempotency-Key`
  header (or body field). Missing → **400 `IDEMPOTENCY_KEY_REQUIRED`**.
  Replaying the same key returns the original order with HTTP 200 and
  `"replayed": true`; the unique index `(user_id, idempotency_key)` makes
  concurrent duplicates impossible.
- **Order lifecycle**: `pending → accepted → preparing → ready_for_pickup →
  out_for_delivery → delivered`, with strict transition and actor checks.
  Order status and payment status are separate; COD settles to `paid` on
  delivery and to `cancelled` on cancellation.
- **Reviews**: only the order's customer, only after `delivered`, once per
  order (`409 REVIEW_EXISTS`); restaurant rating is recomputed.
- **Authorization**: every protected route checks the JWT role and resource
  ownership (address, order, menu item, restaurant, delivery). Cross-tenant
  reads return 404 on purpose.
- **Audit trail**: sensitive admin actions (role changes, deletions, status
  overrides, settings changes) are written to `audit_logs`.

## P2 ops capabilities (Oct 29, 2026)

- **Acceptance deadline**: checkout sets `orders.accept_by`
  (`app_settings.order_accept_timeout_min`, default 15). The maintenance
  loop (`api/services/maintenance.py`, daemon thread started by the app
  lifespan; `MAINTENANCE_INTERVAL_SECONDS=0` disables — tests) auto-cancels
  expired pending orders and alerts admins when food sits unclaimed longer
  than `order_pickup_timeout_min` (one deduped notification, not spam).
- **Reasons**: rejections via `PATCH /orders/{id}/status {"status":
  "cancelled", "note": "..."}` and `POST /orders/{id}/cancel {"reason":
  "..."}` are stored in `orders.cancel_reason` and shown to the other side.
- **Reorder**: `POST /orders/{id}/reorder` rebuilds the basket from a past
  order, skipping unavailable dishes and reporting them (`skipped`), with
  explicit errors for gone/closed kitchens.
- **Ownerless block**: checkout refuses storefronts with no owner
  (`RESTAURANT_NO_OWNER`) — nobody could ever accept them.
- **Promo caps**: `times_used` increments on successful checkout;
  `expires_at` (`PROMO_EXPIRED`) and `max_uses` (`PROMO_EXHAUSTED`) are
  enforced everywhere a promo is evaluated.
- **Riders**: payout per delivery comes from the `rider_payout` setting;
  offline riders see an empty board and can't claim (`RIDER_OFFLINE`);
  `POST /riders/me/remit` records COD cash turned over (can't exceed
  collected COD totals).
- **Notifications**: `notifications` table + `GET /notifications`,
  `GET /notifications/unread-count`, `POST /notifications/{id}/read`,
  `POST /notifications/read-all`. Rows are written inside the business
  transaction (checkout → owner, transitions → customer, claims →
  customer, dispatch → rider).
- **Admin dispatch**: `POST /admin/orders/{id}/assign-rider` when nobody
  claims; `GET /admin/riders` board and `GET /admin/audit-logs` (paged).
- **Owner endpoints**: `GET /restaurants/me/stats` and
  `GET /restaurants/me/reviews` power the owner dashboard.
- **Settings**: `PATCH /admin/settings` now also accepts `rider_payout`,
  `order_accept_timeout_min`, `order_pickup_timeout_min` (validated);
  `GET` returns all five keys.
- **Fix (Oct 29, 2026)**: the notification dedup query used
  `order_id.is_(value)` for non-null ids — legal on SQLite (tests) but a
  syntax error on PostgreSQL ("order_id IS 11"), which made checkout 500.
  It now uses `==` for non-null ids and `is_(None)` only for null ones;
  backend restarted and checkout re-verified live.

## Schema changes

`backend/migrations/versions/` is the source of truth. Apply with:

```powershell
cd backend
.\.venv\Scripts\alembic.exe upgrade head
```

Other useful commands (same folder):

```powershell
.\.venv\Scripts\alembic.exe current                 # applied revision
.\.venv\Scripts\alembic.exe downgrade -1            # roll back one revision
.\.venv\Scripts\alembic.exe revision --autogenerate -m "describe change"
```

`alembic.ini` reads `DATABASE_URL` from `backend/.env`; override a single run
with `alembic -x db_url=postgresql://... upgrade head`.

Revision `7c1d9e4b2a10` (FastAPI hardening) adds:

- `orders.idempotency_key` + unique `(user_id, idempotency_key)`
- `order_items.name_snapshot` (backfilled from `menu_items`)
- `audit_logs`

Revision `b4e7a2f91c6d` (P2 ops support) adds:

- `orders.cancel_reason`, `orders.accept_by`
- `restaurants.opening_hours`, `restaurants.busy_extra_minutes`
- `promo_codes.times_used`, `expires_at`, `max_uses`
- `riders.cash_remitted`
- `notifications` table + indexes

`backend/db/schema.sql` is a generated reference snapshot, not a
migration source. Regenerate it with `pg_dump --schema-only` when needed.

## Layout

```
backend/
  api/
    core/        config, errors, security (JWT), validators, rate limit, logging
    db/          SQLAlchemy models, session factory, Base
    routers/     auth, users, addresses, catalog, cart, orders, riders, admin
    services/    business rules (auth, cart, orders, riders, admin, upload, audit)
    schemas.py   Pydantic request models
    serializers.py  API-compatible response shapes
    dependencies.py JWT user + role guards
    main.py      FastAPI app factory
  migrations/    Alembic revisions
  tests/         pytest acceptance suite
  uploads/       uploaded images, served at /uploads/...
  alembic.ini    Alembic configuration
  run.py         # FastAPI dev server → http://localhost:8000 (delegates to run_api.py)
```

## Deployment notes

- Production server: **one uvicorn worker** — `python run_api.py --no-reload`
  (or `uvicorn api.main:create_app --factory --host 0.0.0.0 --port 8000
  --workers 1`). The login rate limiter (`api/core/rate_limit.py`) is
  **in-process and correct for exactly one worker**; that is the deployed
  design for Cabadbaran scale. Do NOT run multiple workers without first
  swapping `login_limiter` for a shared store — see below.
- Multiple workers: swap `login_limiter` for a Redis-backed sliding window
  (see `api/core/rate_limit.py`, `RedisSlidingWindowLimiter`, commented out
  and ready to activate), install `redis` (`pip install redis`), set
  `REDIS_URL` in `.env`, then run `uvicorn ... --workers N`. Running multiple
  workers with the in-process limiter would let each worker count its own
  hits and effectively multiply every client's allowance by N.
- Set `ENV=production`, a strong `JWT_SECRET_KEY`, explicit `CORS_ORIGINS`,
  and `PUBLIC_BASE_URL=https://your-domain` before launch. Setting
  `ENV=production` also disables the dev-only CORS allowance for loopback
  origins (`http://localhost:<port>` / `http://127.0.0.1:<port>`) so only the
  listed origins are trusted - list every real frontend origin first.
- Uploads are written to `backend/uploads/` and served at `/uploads/...`;
  set `UPLOAD_FOLDER` to move them, or replace
  `api/services/upload_service.py` with object storage later.

## Demo accounts (seeded)

| Role | Username | Email | Password |
|---|---|---|---|
| customer 1 | customer01 | hibikitsukigima+customer1@gmail.com | Customer12345! |
| customer 2 | customer02 | hibikitsukigima+customer2@gmail.com | Customer23456! |
| restaurant | owner01 | hibikitsukigima+owner@gmail.com | Owner12345 |
| rider | rider01 | hibikitsukigima@gmail.com | Rider12345 |
| admin | admin01 | admin@cabago.ph | Admin12345 |
