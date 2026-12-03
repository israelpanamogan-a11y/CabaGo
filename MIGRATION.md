# CabaGo — Migration Guide (Flask/Jinja → Flutter + REST API)

The original server-rendered system (`legacy/app.py`, `legacy/templates/`, `legacy/static/`)
is **untouched**. The new stack lives in two folders:

| Folder        | What it is |
|---------------|------------|
| `backend/`    | **FastAPI** REST API on **:8000** (`api/`, Pydantic v2, SQLAlchemy 2, Alembic) |
| `frontend/` | Flutter client (Riverpod, go_router, dio, feature-first) |

Design is ported 1:1 from `legacy/static/style.css` (orange/cream palette, Plus Jakarta
Sans, radii 16/10/999px, shadows, breakpoints 960px/700px, COD payments,
₱ currency, Asia/Manila timezone).

See [backend/README.md](backend/README.md) for the FastAPI stack, the enforced
business rules and the pytest suite.

> **Delivery area: Cabadbaran City only.** Orders are delivered exclusively to
> places inside Cabadbaran City — every address must name a seeded, deliverable
> barangay (`GET /api/v1/barangays`, 32 rows; upland `Bukid`/`Puting Bato` are
> marked non-deliverable). The city field is pinned to "Cabadbaran City".
> Enforced server-side at **register**, **create/update address**, and
> **checkout** (all return 400 otherwise); the app's register + profile
> dropdowns are fed from that endpoint, so nothing outside the city can be
> selected.

---

## Prerequisites

- **PostgreSQL 18** local ([postgres/postgres] on localhost:5432)
- **Python 3.11+**
- **Flutter 3.47+** (stable)

> **Note (this machine):** the Flutter SDK is installed at `C:\Flutter SDK`
> (space in path). The `objective_c` native-assets hook used by
> `flutter_secure_storage_darwin` crashes on spaced paths. A spaceless junction
> `C:\Users\Israel\flutter-sdk → C:\Flutter SDK` is already created — always run
> flutter through `C:\Users\Israel\flutter-sdk\flutter\bin` (or add it to PATH).

---

## 1. Backend setup (FastAPI)

```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt

# environment
Copy-Item .env.example .env      # then edit DATABASE_URL / JWT_SECRET_KEY

# database (test DB is `cabago_v2` — the old `cabago` DB is left untouched)
psql -U postgres -c "CREATE DATABASE cabago_v2;"

# migrations + demo data (Alembic lives in backend/migrations)
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\python.exe seed.py

# run the FastAPI server
.\.venv\Scripts\python.exe run.py   # http://localhost:8000
# or equivalently:
.\.venv\Scripts\python.exe run_api.py
```

Health check: `GET http://localhost:8000/api/v1/health`
Interactive docs: `http://localhost:8000/docs` (disabled when `ENV=production`)

**Demo accounts (all in cabago_v2):**

| Role              | Username   | Email                              | Password       |
|-------------------|------------|------------------------------------|----------------|
| customer 1        | customer01 | hibikitsukigima+customer1@gmail.com | Customer12345! |
| customer 2        | customer02 | hibikitsukigima+customer2@gmail.com | Customer23456! |
| restaurant owner  | owner01    | hibikitsukigima+owner@gmail.com    | Owner12345     |
| rider             | rider01    | hibikitsukigima@gmail.com          | Rider12345     |
| admin             | admin01    | admin@cabago.ph                    | Admin12345     |

Acceptance tests (in-memory SQLite — no PostgreSQL needed):

```powershell
cd backend
.\.venv\Scripts\python.exe -m pytest
```

## 2. Flutter app

```powershell
cd frontend
flutter pub get

# web — defaults to the FastAPI server on :8000
flutter run -d chrome

# other hosts without editing code:
flutter run -d <android-emulator> `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 `
  --dart-define=API_SERVER_URL=http://10.0.2.2:8000
```

The base URLs live in `frontend/lib/core/network/api_endpoints.dart` and can be
overridden with `--dart-define=API_BASE_URL=…` / `API_SERVER_URL=…`.

Routes (go_router with role guards in `lib/core/router/app_router.dart`):
`/`, `/login`, `/register`, `/dashboard*` (customer), `/owner`, `/rider`,
`/admin`. Signing in sends every role to its own home automatically.

---

## 3. Page / feature mapping (Jinja → Flutter screen → API)

| Old (Jinja page / route)        | New Flutter screen                          | Primary API endpoints |
|---------------------------------|---------------------------------------------|------------------------|
| `landing.html` (`/`)            | `features/shared/screens/landing_screen.dart` | `GET /restaurants/featured` |
| `login.html` (`/login`)         | `features/auth/screens/login_screen.dart`   | `POST /auth/login`, `POST /auth/refresh`, `GET /auth/me` |
| `register.html` (`/register`)   | `features/auth/screens/register_screen.dart` | `POST /auth/register` (+ first address row), `GET /barangays` |
| `dashboard.html` (`/dashboard`) | `features/customer/screens/discover_screen.dart` (+ side basket) | `GET /restaurants`, `GET /restaurants/{id}/menu-items`, `GET /cart`, `POST /cart/items` |
| restaurant detail               | `features/customer/screens/restaurant_screen.dart` | `GET /restaurants/{id}`, `GET …/menu-items`, `POST /cart/items` |
| cart basket column              | `features/cart/widgets/basket_panel.dart` | `GET /cart`, `PATCH/DELETE /cart/items/{cartItemId}`, `POST /cart/promo` |
| checkout                        | `features/customer/screens/checkout_screen.dart` | `POST /cart/promo`, `POST /orders` (+ `Idempotency-Key` header) |
| order tracking                  | `features/customer/screens/tracking_screen.dart` (5 s timeline polling) | `GET /orders/{id}`, `GET /orders/{id}/timeline`, `POST /orders/{id}/cancel` |
| "My orders" band                | `features/customer/screens/orders_screen.dart` | `GET /orders` (paginated) |
| profile / addresses / favorites | `features/customer/screens/profile_screen.dart` | `PATCH /users/me`, `GET/POST/PATCH/DELETE /addresses[ …]`, `GET /barangays` (delivery-area dropdown), `GET/POST/DELETE /users/me/favorites/{rid}` |
| restaurant portal (owner)       | `features/owner/screens/owner_screen.dart` | `GET /restaurants/me`, `POST/PATCH/DELETE /menu-items…`, `PATCH /menu-items/{id}/availability`, `PATCH /restaurants/{id}`, `GET /orders`, `PATCH /orders/{id}/status` |
| rider portal                    | `features/rider/screens/rider_screen.dart` | `GET /riders/me` (+stats), `GET /riders/available`, `POST /riders/claim`, `GET /riders/deliveries`, `PATCH /riders/deliveries/{id}` |
| `admin.html` (`/admin`)         | `features/admin/screens/admin_screen.dart` | `GET /admin/stats`, `/admin/users` (+ `PATCH …/role`), `/admin/restaurants` (+activate/feature), `/admin/orders` (+force status), `/admin/promos` (+toggle), `/admin/barangays`, `/admin/settings` |

### Cart payload contract (fixed during build)

- `GET /cart` returns items as `{id: cart_item_id, menu_item_id: menu_pk, …menu fields}`.
- Checkout uses `item["menu_item_id"]`.
- `PATCH/DELETE /cart/items/<cart_item_id>` target the **CartItem PK**.
- Flutter `CartItemModel.fromMap` maps `id`→cart PK, `menu_item_id`→`MenuItem.id`.

### FastAPI contract changes (vs the original API)

All paths, field names, status codes and the error envelope are unchanged.
Only these deliberate, documented behaviours were added:

| Situation | Response |
|---|---|
| Add a dish from a different restaurant | `409` `CART_RESTAURANT_CONFLICT`; basket untouched. Resend with `"confirm_replace": true` to swap (Flutter now shows a "Start a new basket?" dialog) |
| `POST /orders` without `Idempotency-Key` | `400` `IDEMPOTENCY_KEY_REQUIRED` |
| Same `Idempotency-Key` replayed | `200`, original order, `"replayed": true` |
| Non-COD payment method | `400` `PAYMENT_METHOD_UNAVAILABLE` |
| Error bodies | now also carry a machine-readable `error.code` (Flutter `ApiException.code`) |
| `/auth/me` | wrapped as `{"user": …}` (already what Flutter reads) |

---

## 4. Structure

```
backend/
  api/               # FastAPI app factory, routers, services, core, db, serializers
    main.py          # create_app() — CORS, errors, logging, /uploads, /docs
  tests/             # pytest acceptance suite (SQLite, no DB required)
  migrations/        # Alembic revisions (apply with: alembic upgrade head)
  uploads/           # uploaded images, served at /uploads/...
  alembic.ini        # Alembic configuration (reads DATABASE_URL from .env)
  run.py         # FastAPI dev server → http://localhost:8000
  seed.py            # demo data (roles, users, restaurants, dishes, barangays)
frontend/lib/
  app.dart           # MaterialApp.router + theme entry
  core/              # theme, router, models, network (dio + JWT interceptor), utils
  features/
    auth/            # controller, repository, register/login screens
    discover/        # catalog providers (filter, restaurants, detail, favorites)
    cart/            # cart controller + basket panel
    orders/          # order list providers
    profile/         # address providers + profile screen
    customer/screens/  # discover, restaurant, checkout, orders, tracking, profile
    owner/screens/     # owner portal
    rider/screens/     # rider portal
    admin/screens/     # admin console
    shared/          # widgets (layout/cards/basket/tracker/pills/buttons) + state views
```

## 5. Cutover checklist

1. `cd backend && .\.venv\Scripts\python.exe -m pytest` → all green.
2. Start FastAPI (`python run.py`), open `http://localhost:8000/docs`, and
   sign in with each demo account.
3. Run the Flutter app against :8000 (`flutter run -d chrome`), then exercise:
   browse → add to cart → switch restaurant (dialog) → checkout → owner
   accept/prepare → rider claim/pickup/deliver → review → admin console.
4. Point DNS / the production build's `API_BASE_URL` at the FastAPI host.

The legacy Flask API (`backend/app/`, `backend/run.py`, `gunicorn.conf.py`,
Flask dependencies and `scripts/smoke_test.py`) has been removed. Alembic is
now standalone (`alembic upgrade head`); Flask is no longer required to run
the backend or apply migrations.

## 6. Open decisions

- The old `cabago` PostgreSQL database is untouched. Whether it should be
  replaced by `cabago_v2` (schema is a superset) is left to you.
- GCash/card payments are stubbed — COD is the only live payment method and
  the API rejects anything else.
- Google sign-in buttons are visual stubs.
- The login rate limiter is in-process; move it to Redis before running more
  than one API worker.
- `package:js`-era `flutter_secure_storage` was upgraded to v11 (the old 9.x
  used `dart:html` APIs removed from the current Flutter Web toolchain).
