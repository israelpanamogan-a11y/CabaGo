# CabaGo — local food delivery for Cabadbaran City

FastAPI backend + Flutter client (customer, restaurant, rider, admin).
Clean cash-on-delivery orders, one restaurant per basket, server-side
pricing, live order tracking.

Stack: **FastAPI** (`backend/`) · **Flutter + Riverpod + go_router** (`frontend/`)
· PostgreSQL `cabago_v2` · Alembic · pytest.

The old server-rendered Flask/Jinja site and its schema live in `archive/`
for reference only. See [PLAN.md](PLAN.md) for the product roadmap and
[MIGRATION.md](MIGRATION.md) for how the current stack came about.

---

## Quick start (4 commands)

Need PostgreSQL 18 running on localhost:5432 and Python 3.11+.

```powershell
# 1 - backend deps + environment
cd backend; python -m venv .venv
.\.venv\Scripts\pip install -r requirements.txt
Copy-Item .env.example .env      # edit DATABASE_URL / JWT_SECRET_KEY

# 2 - database + demo data
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\python.exe seed.py

# 3 - API on :8000
.\.venv\Scripts\python.exe run.py

# 4 - Flutter app (another terminal)
cd ..\frontend; flutter pub get; flutter run -d chrome
```

- API root: `http://localhost:8000/api/v1` · health: `…/api/v1/health`
- Docs: `http://localhost:8000/docs`
- Flutter web runs on a **random port** and is allowed automatically in
  development CORS (localhost/127.0.0.1, any port). Set `ENV=production` to
  restrict to the explicit `CORS_ORIGINS` list.

Tests (in-memory SQLite, no PostgreSQL needed):
`cd backend && .\.venv\Scripts\python.exe -m pytest`

## Demo accounts

| Role              | Username    | Email                              | Password       |
|-------------------|-------------|------------------------------------|----------------|
| customer 1        | customer01  | hibikitsukigima+customer1@gmail.com | Customer12345! |
| customer 2        | customer02  | hibikitsukigima+customer2@gmail.com | Customer23456! |
| restaurant owner  | owner01     | hibikitsukigima+owner@gmail.com    | Owner12345     |
| rider             | rider01     | hibikitsukigima@gmail.com          | Rider12345     |
| admin             | admin01     | admin@cabago.ph                    | Admin12345     |

## Layout

```
backend/    FastAPI: api/ (routers, services, core, db), alembic.ini,
            migrations/, tests/, seed.py, run.py (dev server)
frontend/   Flutter: lib/core (theme, router, network), lib/features/*
archive/    legacy Flask/Jinja site + old schema (reference only)
docs        PLAN.md (roadmap), MIGRATION.md (cutover history)
```

Business rules (delivery area, basket conflict, COD-only, idempotent
checkout, review rules, RBAC) are enforced server-side — see
[backend/README.md](backend/README.md) for the full list.

## Production & operations

**Configuration (fail-fast).** With `ENV=production` the API refuses to
boot unless *all* of these hold — each violation crashes startup with a
message naming the fix:

- `JWT_SECRET_KEY` is a strong 32+ character secret (not the dev default)
- `CORS_ORIGINS` is an explicit comma-separated list (no `*`)
- `PUBLIC_BASE_URL` starts with `https://` (terminate TLS at your proxy)

Swagger UI (`/docs`) and `/openapi.json` are disabled in production;
loopback CORS allowances are dropped so only `CORS_ORIGINS` applies.

**Workers & rate limiting.** Run **one** API worker (`python run.py`).
The login rate limiter is in-process by design and correct for a single
process at Cabadbaran scale (PLAN §9). Before scaling to multiple
workers, move the limiter to Redis first — see the docstring at the top
of `backend/api/core/rate_limit.py`.

**Backups (nightly `pg_dump`).**

```powershell
cd backend
.\.venv\Scripts\python.exe scripts\backup.py            # dump + rotate (keep 7)
.\.venv\Scripts\python.exe scripts\backup.py --keep 14  # custom retention
```

Dumps land in `backend/backups/cabago_<stamp>.dump` (pg custom format).
Schedule it — Task Scheduler (Windows) or cron examples are in the
`scripts/backup.py` docstring. Restore (rehearsed 2026-11-04: dump →
scratch DB → counts verified → dropped):

```powershell
psql -U postgres -c "CREATE DATABASE cabago_restore;"
pg_restore --no-owner -U postgres -d cabago_restore backend\backups\cabago_<stamp>.dump
```

**Demo reset.** `python seed.py --reset` drops every table and reseeds
the demo data (accounts, restaurants, dishes, promos). It refuses to run
when `ENV=production` unless `ALLOW_PROD_RESET=yes` is also set.

**Flutter builds.**

```powershell
cd frontend
flutter build web --source-maps                 # → build/web (static hosting)
flutter build apk --release                     # rider/owner Android app
flutter test                                    # login / checkout / owner-accept flows
```

Point a build at a real server with dart-defines:

```powershell
flutter build web --dart-define=API_BASE_URL=https://api.cabago.example/api/v1 `
                 --dart-define=API_SERVER_URL=https://api.cabago.example
```

**Fresh-machine acceptance:** the four Quick-start commands above +
`flutter test` + `pytest` give a working, seeded system in under 10
minutes on a machine with PostgreSQL 18, Python 3.11+ and Flutter.
