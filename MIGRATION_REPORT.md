# CabaGo — FastAPI migration execution report

_Date: 2026-10-29_

The Flask REST API was replaced by a FastAPI service that the existing
Flutter client can talk to unchanged: same paths, field names, status codes
and error envelope. PostgreSQL data (`cabago_v2`) and bcrypt password hashes
were preserved. The legacy Flask package has since been removed; FastAPI on
:8000 is the only backend, and Alembic runs standalone.

---

## 1. What was built

### FastAPI application (`backend/api/`)

| Area | Files |
|---|---|
| App factory, CORS, handlers, `/uploads`, docs | `api/main.py`, `backend/run_api.py` |
| Settings from `backend/.env` | `api/core/config.py` |
| Error envelope + validation mapping | `api/core/exceptions.py` |
| JWT access/refresh, bcrypt | `api/core/security.py` |
| Login rate limiting | `api/core/rate_limit.py` |
| Request IDs + structured logs | `api/core/logging.py` |
| Pagination | `api/core/pagination.py` |
| Models (SQLAlchemy 2) | `api/db/models.py` |
| Serializers (API-compatible JSON) | `api/serializers.py` |
| Pydantic request schemas | `api/schemas.py` |
| Business services | `api/services/*.py` |
| Routers (61 paths) | `api/routers/*.py` |
| JWT user + role dependencies | `api/dependencies.py` |

### Database hardening (migration `7c1d9e4b2a10`)

- `orders.idempotency_key` + unique index `(user_id, idempotency_key)`.
- `order_items.name_snapshot` — backfilled from `menu_items` (9 rows in the
  dev DB); order history survives menu renames.
- `audit_logs` — role changes, deletions, status overrides and settings edits.

A pre-migration backup is at
`backups/cabago_v2_before_fastapi_20261029.sql`.

### Flutter client

- `ApiConfig.baseUrl` / `serverUrl` now default to **:8000** and can be
  overridden with `--dart-define=API_BASE_URL=…` / `API_SERVER_URL=…`.
- `ApiException` carries the server's `error.code` and exposes `fieldError()`.
- Add-to-cart now returns a typed `CartAddResult`; a
  `CART_RESTAURANT_CONFLICT` opens a **"Start a new basket?"** confirmation
  dialog (discover + restaurant screens) and only then resends with
  `confirm_replace: true`. The basket is never cleared silently.
- Checkout sends a per-attempt `Idempotency-Key`; a retry after a timeout
  replays the original order instead of duplicating it.
- Error copy points at `python run.py`.

### Docs / config

- `backend/README.md` — FastAPI setup, policies, tests, deployment.
- `MIGRATION.md` — new stack, run commands, contract changes, cutover checklist.
- `backend/.env.example` — FastAPI/ENV/CORS settings (explicit origins, no `*`).
- `backend/requirements.txt` — FastAPI group + test dependencies added.
- `backend/pytest.ini` — reproducible `pytest` run from `backend/`.
- `backend/db/schema.sql` - regenerated `pg_dump --schema-only` reference
  snapshot (replaces the stale legacy schema; legacy files live in `archive/`).

---

## 2. Policies made explicit

| Policy | Server behaviour |
|---|---|
| Delivery area | Only seeded, deliverable Cabadbaran barangays. Enforced on register/address/checkout → `400 OUTSIDE_DELIVERY_AREA` |
| One restaurant per basket | `409 CART_RESTAURANT_CONFLICT`; explicit `confirm_replace` required |
| Pricing | Every price, fee, promo and total recalculated from the DB |
| Payment | COD only → `400 PAYMENT_METHOD_UNAVAILABLE` |
| Duplicate submissions | `Idempotency-Key` required → `400 IDEMPOTENCY_KEY_REQUIRED`; replay → `200` + `"replayed": true` |
| Order vs payment status | Separate fields; COD → `paid` on delivery, `cancelled` on cancellation |
| Reviews | Delivered orders only, once → `409 REVIEW_EXISTS`, rating recomputed |
| Authorization | Role + ownership checks on every protected route; cross-tenant reads return 404 |
| Admin actions | Written to `audit_logs` |
| CORS | Explicit origins only (`CORS_ORIGINS` list, no wildcard) |
| Docs | `/docs` + `/openapi.json` enabled only outside production |

---

## 3. Verification

### Automated acceptance suite — 38 passed

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest
# 38 passed
```

Coverage maps to the plan's §13 criteria:

| Acceptance criterion | Test |
|---|---|
| Registration, login, token validation, role restrictions | `test_auth.py` (11 tests) |
| Customers cannot access another customer's addresses/orders | `test_catalog_cart.py::test_addresses_are_private_to_their_owner`, `test_orders.py::test_orders_are_isolated_between_customers` |
| Restaurant users cannot modify another restaurant's menu/orders | `test_catalog_cart.py::test_restaurant_owners_cannot_edit_other_stores`, `test_orders.py::test_orders_are_isolated_between_restaurants` |
| Riders cannot update unassigned deliveries | `test_orders.py::test_rider_claim_and_delivery_isolation` |
| Closed restaurants / unavailable items rejected | `test_catalog_cart.py`, `test_orders.py::test_checkout_rejections` |
| Cart cannot mix restaurants / no silent erase | `test_catalog_cart.py::test_cart_conflict_never_silently_erases_the_basket` |
| Server recalculates prices/totals | `test_orders.py::test_checkout_recalculates_prices_from_the_database` |
| Invalid quantities/fees/discounts/payment methods rejected | `test_catalog_cart.py`, `test_orders.py::test_checkout_rejections` |
| Out-of-area checkout rejected | `test_orders.py::test_checkout_rejections` |
| Invalid transitions rejected | `test_orders.py::test_status_transition_rules` |
| Duplicate submissions don't duplicate orders | `test_orders.py::test_same_idempotency_key_returns_the_original_order` |
| Cancellation/payment rules | `test_orders.py::test_cancellation_rules` |
| Admin-only endpoints | `test_orders.py::test_admin_endpoints_and_audit_trail` |
| Reviews once, delivered only | `test_orders.py::test_reviews_only_for_delivered_orders_once` |
| Full customer→restaurant→rider→admin flow | `test_e2e.py::test_full_order_lifecycle` |

### Real PostgreSQL + running FastAPI

- Health, admin login/stats, `/auth/me`, restaurants, 32 barangays, customer
  `/users/me` + cart, owner `/restaurants/me`, rider `/riders/me`: all 200.
- Checkout smoke: `201` → replay same key `200` with the same order id →
  missing key `400 IDEMPOTENCY_KEY_REQUIRED`.
- The smoke order was cancelled and hard-deleted through the admin endpoint.

### Migration rollback / re-apply

Exercised on `cabago_v2` after confirming no live idempotency keys existed:

1. `flask db downgrade 5161293a74e8` - columns/table removed, version reverted.
2. `flask db upgrade` - columns/table restored, 9 name snapshots re-backfilled.
3. 8 existing orders untouched throughout.

> These were run through Flask-Migrate while it was still installed. The same
> revisions are now applied with plain Alembic:
> `alembic downgrade 5161293a74e8` / `alembic upgrade head`.

### Flutter

- `flutter analyze` → **No issues found**.
- `flutter build web` → **Built build/web**.
- Served `build/web` and opened it in Chromium against the running FastAPI:
  the app booted, called
  `GET http://localhost:8000/api/v1/restaurants/featured?limit=3`, received
  `200` with a valid CORS header (`access-control-allow-origin:
  http://127.0.0.1:5173`) and rendered the catalog payload.
- Caveat: the in-app browser could not capture screenshots in this session, so
  the visual UI was not pixel-verified; API/Dio-level behaviour and the full
  order flow are covered by the automated suite.

---

## 4. How to run now

```powershell
# terminal 1 - FastAPI
cd backend
.\.venv\Scripts\python.exe run.py        # http://localhost:8000 (or run_api.py)

# terminal 2 — Flutter web (defaults to :8000)
cd frontend
flutter run -d chrome
```

Apply migrations after model changes:

```powershell
cd backend
.\.venv\Scripts\alembic.exe upgrade head
```

### Legacy Flask removal (completed)

- Deleted `backend/app/`, `backend/run.py`, `backend/gunicorn.conf.py`,
  `backend/scripts/smoke_test.py` and `backend/scripts/seed_debug.py`.
- Removed Flask/Flask-Migrate/Flask-JWT/CORS/marshmallow from
  `requirements.txt`; the API uses only FastAPI, SQLAlchemy, Alembic and PyJWT.
- Alembic is now standalone: new `backend/alembic.ini` (`script_location`,
  `prepend_sys_path`) and a plain `backend/migrations/env.py` that reads
  `DATABASE_URL` from `.env`. `flask db` is no longer needed.
- `seed.py` was ported to SQLAlchemy 2 sessions (`api.db.session`); uploads
  now live in `backend/uploads/` instead of the deleted Flask package.

---

## 5. Remaining work

1. Run the Flutter app through the full order flow against :8000 in a visible
   browser (login → cart → conflict dialog → checkout → owner → rider → review
   → admin). The API side is automated; this is the last manual UI pass.
2. Move the login rate limiter to Redis before running multiple API workers.
3. Point the production build at the FastAPI host and keep the
   `backups/cabago_v2_before_fastapi_20261029.sql` restore procedure on hand.
