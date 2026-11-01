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

| Role              | Email                | Password    |
|-------------------|----------------------|-------------|
| customer          | customer@cabago.ph   | Customer123 |
| restaurant owner  | owner@cabago.ph      | Owner12345  |
| rider             | rider@cabago.ph      | Rider12345  |
| admin             | admin@cabago.ph      | Admin12345  |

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
