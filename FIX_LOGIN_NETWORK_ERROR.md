# CabaGo login — root cause and fix

## Symptom

Typing the seeded credentials (`admin@cabago.ph` / `Admin12345`) on
`http://localhost:5077/#/login` fails with **"Network error. Please try again."**

## What was actually wrong

There were two independent problems, and the generic error message hid both.

1. **The API was hitting the legacy database.**
   `backend/.env` did not exist, so the backend fell back to
   `postgresql://postgres:postgres@localhost:5432/cabago`. That database still
   has the *old server-rendered* schema (`users.role`), while the REST API models
   expect `users.role_id`, `users.is_active`, etc. Every query failed with
   `column users.role_id does not exist`.

   The correct database is **`cabago_v2`** (built by Alembic migrations +
   `seed.py`, holds the demo accounts including the admin above).

2. **The Flutter client reported any unexpected response as "Network error".**
   `_fromDio()` in `frontend/lib/core/network/api_client.dart` only understood the
   API's `{"success": false, "error": ...}` envelope. A 500 page, a 404 from
   a different service on the port, or a blocked CORS request all collapsed into
   the same misleading message.

## Current setup

| File | Setting |
|------|---------|
| `backend/.env` | `DATABASE_URL=.../cabago_v2`, `JWT_SECRET_KEY`, `ENV=development`, explicit `CORS_ORIGINS` (no wildcard) |
| `backend/api/core/config.py` | Validated settings; defaults to `cabago_v2` |
| `backend/.env.example` | Same defaults + a warning about the legacy DB |
| `frontend/lib/core/network/api_client.dart` | Real error details: 5xx → "server hit an error (500)", 404 → "endpoint not found", unreachable API → "Can't reach the CabaGo server at http://localhost:8000" |
| `frontend/lib/core/network/api_endpoints.dart` | FastAPI base URL `http://localhost:8000/api/v1`, overridable with `--dart-define` |

## Verified

```text
GET  http://localhost:8000/api/v1/health          -> 200 {"status":"ok",...}
POST http://localhost:8000/api/v1/auth/login      -> 200 with user + tokens
     {"email":"admin@cabago.ph","password":"Admin12345"}
```

## Run it

```powershell
# terminal 1 — FastAPI on port 8000
cd backend
.\.venv\Scripts\python run.py

# terminal 2 — Flutter web on port 5077
cd frontend
flutter run -d web-server --web-port 5077 --web-hostname localhost
```

Then sign in with `admin01` / `Admin12345` (or `customer01` /
`Customer12345!`, `customer02` / `Customer23456!`, `owner01` / `Owner12345`,
`rider01` / `Rider12345`).

## If login still fails

- Check `http://localhost:8000/api/v1/health` in the browser first.
- Watch the `python run.py` console — database errors and request IDs are
  printed there.
- Make sure no other process is serving the API port. The API uses **8000**.
- If you changed the port, update `backend/run.py` (or `API_PORT`) and
  `frontend/lib/core/network/api_endpoints.dart` (`ApiConfig.baseUrl`).
- If the browser blocks the request with a CORS error, check `ENV` in
  `backend/.env`: in development any `http://localhost:<port>` /
  `http://127.0.0.1:<port>` origin is allowed automatically. Set
  `ENV=production` only after listing your real frontend origins in
  `CORS_ORIGINS`, then restart the API.
