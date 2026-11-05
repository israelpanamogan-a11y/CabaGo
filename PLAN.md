# CabaGo — Full System Plan (v2: FastAPI + Flutter)
**Local food delivery for Cabadbaran City — from where the code is today to "done"**

_Rewritten Oct 29, 2026 after auditing the actual code. The old plan described the Flask/Jinja app; that app now lives in `legacy/`._

---

## 0. Answer to the open question in `PROBLEM OR ISSUES (NOT FIXED YET).txt`

> *"What will happen if a customer orders food? Which restaurant gets the order?"*

**The restaurant whose dishes are in the customer's basket gets the order. There is no matching or bidding.** Here is exactly what the code does:

1. **One restaurant per basket.** Adding a dish from a different restaurant returns `409 CART_RESTAURANT_CONFLICT`; the app asks "Start a new basket?". So every order belongs to exactly one restaurant (`orders.restaurant_id`).
2. **Checkout** (`POST /orders`) re-prices everything from the DB, checks the address is inside a deliverable Cabadbaran barangay, checks the restaurant is open and the dishes are available, then creates `orders` + `order_items` + `payments (cod, pending)` + a `pending` history row.
3. **Who sees it:** the user whose id equals `restaurants.owner_user_id` (role `restaurant`) sees it in `/owner → Incoming orders`. Other restaurants get a 404 for it. Admin sees all orders.
4. **Restaurant acts:** `pending → accepted → preparing → ready_for_pickup` (or cancels up to `preparing`).
5. **Rider:** when the order is `ready_for_pickup`, it appears in **every** rider's "available pickups". The first rider to tap *Claim* wins (unique index on `deliveries.order_id`; the loser gets `409`). Rider then does `picked_up` → `delivered`; the order flips to `out_for_delivery` → `delivered`, and COD payment becomes `paid`.
6. **Customer** watches all of this on the tracking screen (5-second polling) and can review once delivered.

**Weak spots this exposes (fixed in the roadmap below):**

| Problem | Why it matters | Fix (phase) |
|---|---|---|
| Owner and rider screens **do not auto-refresh** (only the customer tracker polls) | A restaurant won't notice a new order unless they tap refresh — the #1 operational failure | P1 |
| Restaurant never *times out* | A `pending` order nobody accepts sits forever | P2 (auto-cancel after N min, setting in `app_settings`) |
| A restaurant with no owner account (`owner_user_id` NULL) can take orders that nobody can accept | Orders stuck until admin intervenes | P2 (block checkout / hide restaurant unless it has an owner) |
| Every rider sees every ready order, citywide | Fine for 3 riders, bad for 30 | P5 (barangay zones / nearest-first) |
| No "reject with reason" or "out of stock" action for the restaurant | Customer just sees "Cancelled." | P2 |
| Rider earnings are a hard-coded ₱30 | Doesn't match the delivery fee the customer paid | P2 |

---

## 1. Vision & actors

Motto: *Good food, delivered. Sa Cabadbaran pa.*

| Actor | Role value | Home route | Status |
|---|---|---|---|
| Customer | `customer` | `/dashboard` | Built; needs polish (§4) |
| Restaurant partner | `restaurant` | `/owner` | Built; needs live alerts + stats |
| Rider | `rider` | `/rider` | Built; needs live feed + earnings |
| Admin | `admin` | `/admin` | Built; needs live ops view + analytics |

---

## 2. Where the system really is (audited)

**Backend (FastAPI, :8000)** — done and tested (38 pytest tests): JWT auth + refresh, role guards, cross-tenant 404s, cart with conflict rule, promo engine, idempotent checkout, order state machine with actor rules, rider claim/pickup/deliver, reviews (once, delivered only, rating recomputed), audit log, uploads, 32 seeded barangays, Alembic migrations.

**Frontend (Flutter, Riverpod + go_router + dio)** — screens exist for landing, login, register, discover (dashboard), restaurant, checkout, orders, tracking, profile/addresses/favorites, owner portal (orders/menu/settings), rider portal, admin console (overview/orders/users/restaurants/promos/settings).

**Found by reading the code (not in any earlier doc):**

| # | Finding | Severity |
|---|---|---|
| 1 | Only `tracking_screen.dart` polls. Owner, rider and admin views are static until manual refresh | **High** |
| 2 | No page transitions: `GoRoute(builder:)` uses the default platform route | Medium (this is the "transition" you asked about) |
| 3 | Review API exists (`POST /orders/{id}/review`) but **no Flutter review UI** | **High** (core loop incomplete) |
| 4 | "Order again" band only links to *tracking*; it does not rebuild the cart | Medium |
| 5 | Notification bell in discover header is a stub; no notifications table | Medium |
| 6 | Image upload helper exists in `api_client.dart`, but dish/restaurant forms take a URL only; no picker | Medium |
| 7 | Owner portal has no stats (today's orders, revenue, best sellers) | Medium |
| 8 | Admin overview shows 8 counters only; no charts, no "needs attention" list | Medium |
| 9 | Google sign-in buttons are visual stubs; `onTap: () {}` in login | Low (hide or remove) |
| 10 | `PLAN.md`/`README.md` still describe Flask. `backend/.env` (with secrets), `.venv/`, `.dart_tool/chrome-device/` (a browser profile!) and Gradle caches are inside the zip | Hygiene — see P0 |

---

## 3. "Transition" — two meanings, both covered

### 3a. Migration cutover (Flask → FastAPI + Flutter)
Already done in code. Remaining to *close* it:
- [ ] Manual full-flow UI pass in a visible browser (login → cart → conflict dialog → checkout → owner accept/prepare → rider claim/deliver → review → admin). This is the last open item in `MIGRATION_REPORT.md`.
- [ ] Decide `cabago` (old DB) vs `cabago_v2`. Recommendation: **keep `cabago_v2` as the only DB, archive the old one with `pg_dump`, then drop it** to remove the "wrong database" trap documented in `FIX_LOGIN_NETWORK_ERROR.md`.
- [ ] Move `legacy/` and `db/` into `archive/` (or delete after tagging a git release `legacy-final`). Keep one schema source: Alembic.
- [ ] Rewrite root `README.md` for the new stack (4-command setup, demo accounts, screenshots).

### 3b. UI motion & screen transitions (design spec)

Use one motion language everywhere. Put the constants in `core/theme/app_tokens.dart`:

| Token | Value | Used for |
|---|---|---|
| `Motion.fast` | 150 ms, `easeOut` | hover/press, chip select, button state |
| `Motion.base` | 250 ms, `easeInOutCubic` | page transitions, panel open/close, tab switch |
| `Motion.slow` | 400 ms, `easeOutCubic` | order-tracker progress, success check |

Transitions per navigation type (implement with `CustomTransitionPage` in `app_router.dart`):

| Navigation | Transition |
|---|---|
| Landing ↔ Login ↔ Register | Fade + 12 px upward slide (base) |
| Discover → Restaurant | Shared-element `Hero` on the restaurant photo + slide-in (base) |
| Restaurant → Checkout | Slide from right (base) |
| Checkout → Tracking (after placing order) | Fade-through + success checkmark scale (slow) — *replace*, don't push, so Back doesn't return to a spent checkout |
| Role portals (owner/rider/admin tab switch) | `AnimatedSwitcher` cross-fade (fast) |
| Basket panel | Slide-in drawer on mobile, sticky column on desktop (≥ 960 px) |
| New order arrives (owner) | Card slides in at top + soft pulse border for 3 s, plus sound (see §6) |
| Order status change (customer) | Tracker dot fills with `AnimatedContainer`; line draws left→right |

Rules: respect `MediaQuery.disableAnimations` (reduced motion); never animate more than one large element at once; skeleton loaders (shimmer) instead of spinners for lists.

---

## 4. Design system (single source of truth)

Already in code (`core/theme/*`) — keep, and document so every new screen follows it:

- **Palette:** brand `#F4602C`, brandDark `#D94E1D`, brandSoft `#FDEEE6`, cream `#FAF6F2`, ink `#26221F`, muted `#8D857C`, line `#ECE5DE`, success `#1E874B`, error `#C0392B`.
- **Type:** Plus Jakarta Sans — Display 28/800, Title 20/700, Body 14/500, Caption 12/600 (uppercase + letterspacing for labels like "DELIVER TO").
- **Shape/elevation:** radii 16 (cards) / 10 (inputs) / 999 (pills & buttons); one soft shadow level for cards, one for floating panels.
- **Breakpoints:** ≥ 960 px = 3-column (nav / content / basket); 700–959 = 2-column; < 700 = single column with bottom navigation.
- **Currency/time:** `₱1,234.50`; times in Asia/Manila; ETA as a range ("20–35 min").

To add:
- [ ] **Role accents** (same brand, different header chip): customer = orange, restaurant = deep green, rider = blue, admin = charcoal — so a person with two accounts never confuses portals.
- [ ] **Status color map** used by *every* status pill (one `OrderStatus` extension, already in `order_status.dart`): pending amber → accepted blue → preparing orange → ready purple → out for delivery teal → delivered green → cancelled red/grey.
- [ ] **Empty / error / loading** components for every list (already in `state_views.dart`; make sure every screen uses them — no raw `Text("No data")`).
- [ ] **Accessibility:** 44 px minimum tap targets, contrast ≥ 4.5:1 on text over photos (add a dark gradient scrim), semantic labels on icon buttons, text scales to 130 % without overflow.
- [ ] **Mobile bottom nav** for customer: Home · Search · Orders · Profile (basket as a floating button with count badge).
- [ ] **Image fallback:** gradient + emoji when a photo fails (landing/discover already do this; apply to dish rows and owner/admin lists).

---

## 5. What is inside each dashboard

### 5.1 Customer — `/dashboard` (Discover)
Header: **Deliver to** (default address, tap to switch) · search · notification bell · profile.
Body, in order:
1. **Active order banner** — if any open order: status pill + ETA + "Track" (replaces the current stub "reorder band" when an order is in progress).
2. **Category chips** (from `categories`, with icons) → filters grid.
3. **Open now / Closed** restaurant grid — card: photo, name, cuisine, ⭐ rating (count), delivery fee, ETA, badge, ♡ favorite. Closed restaurants greyed with "Opens …" and non-clickable add buttons.
4. **Popular dishes** row (bestsellers across restaurants).
5. **Order again** — last delivered order → **real reorder** (rebuilds the basket, handles the restaurant-conflict dialog).
6. **Favorites** shelf.
7. **Basket panel** (right column / drawer): items, qty steppers, promo field, subtotal, delivery fee, service fee, discount, total, **Checkout**.
Other customer screens: Restaurant (menu grouped by tag, reviews list), Checkout (address picker, note to restaurant, COD, summary), Orders (tabs *Active / Past*), Tracking (timeline, rider name/phone once assigned, cancel while allowed, **review sheet after delivery**), Profile (details, addresses limited to deliverable barangays, favorites, sign out).

### 5.2 Restaurant partner — `/owner`
**Overview tab (new)** — today: orders, revenue, avg prep time, acceptance rate; best sellers; low-stock/unavailable dishes; "Open/Closed" master switch with a confirmation; busy-mode (+10 min on ETA).
**Orders tab (live board)** — Kanban columns *New → Preparing → Ready → Out*; auto-refresh every 5–10 s; **new-order alert** (sound + highlighted card + browser title badge); one-tap *Accept / Reject (reason) / Mark preparing / Mark ready*; order card shows items, notes, customer first name + barangay (hide full phone until rider picks up), payment = COD with the amount to be collected, countdown to auto-cancel.
**Menu tab** — grouped list; availability toggle (instant); create/edit with **image upload**; bestseller flag; search.
**Reviews tab (new)** — ratings, comments, average.
**Settings tab** — storefront info, delivery fee, ETA, opening hours (new: weekly schedule), image upload.

### 5.3 Rider — `/rider`
**Top:** availability toggle (online/offline — uses `riders.is_available`; offline riders are not shown claim buttons), today's deliveries + earnings.
**Available pickups** (live, 5 s): restaurant name + barangay, drop-off barangay, order value, **pay-out for this job**, distance hint (barangay-based), *Claim*.
**Active delivery (focus mode):** one big card — restaurant address → customer address, items count, **amount to collect (COD)**, call buttons (restaurant / customer), *Picked up* → *Delivered* (confirm dialog; cannot skip).
**History & earnings:** list by day, weekly total, cash-to-remit total (COD collected).

### 5.4 Admin — `/admin`
**Overview (upgrade):** KPI cards (orders today, open orders, GMV, active riders online, new users) · orders-per-day chart (14 days) · **Needs attention** list (pending > N min, ready with no rider > N min, restaurants closed with open orders, restaurants without an owner) · top restaurants.
**Orders:** live table, filter by status/restaurant/date, search by id/customer, force-status (audited), order detail drawer with full timeline.
**Users:** search, change role, deactivate (not delete), create rider/partner account, link a restaurant owner.
**Restaurants:** create, assign owner, activate/feature/close, categories.
**Riders (new tab):** list, online status, deliveries, cash-to-remit, approve/suspend.
**Promos:** create/toggle/delete + **times used** (needs `promo_codes.times_used`, see §9).
**Delivery area:** barangays + per-barangay fee + deliverable toggle (endpoints exist).
**Reviews:** moderate/delete (endpoint exists).
**Settings:** service fee, rider pay-out per delivery, auto-cancel minutes, support phone.
**Audit log (new tab):** read-only view of `audit_logs`.

---

## 6. Order system — the finished version

### 6.1 State machine (already enforced server-side; keep)
```
pending ─► accepted ─► preparing ─► ready_for_pickup ─► out_for_delivery ─► delivered
   │          │            │              │
   └──────────┴────────────┴──────────────┴──► cancelled
```
| Transition | Who | Notes |
|---|---|---|
| pending → accepted | restaurant, admin | **new:** auto-cancel if not accepted within `ORDER_ACCEPT_TIMEOUT_MIN` (default 10) |
| accepted → preparing → ready | restaurant, admin | |
| ready → out_for_delivery | rider (via *picked up*), admin | requires a claimed delivery |
| out_for_delivery → delivered | rider, admin | COD becomes `paid` |
| cancel | customer: pending/accepted · restaurant: up to preparing · admin: before on-road | **new:** restaurant cancel/reject requires a reason shown to the customer |

### 6.2 Missing pieces to add
- **Reject reason** (`order_status_history.note` already exists → just expose a reason picker: *Out of stock · Too busy · Closing soon · Other*).
- **Auto-cancel job** (a lightweight background task on app startup using `asyncio`, or a cron-triggered endpoint) for stale `pending` and for `ready_for_pickup` with no rider after N minutes → alert admin instead of cancelling.
- **Rider fallback:** if no rider claims in 10 min, flag on the admin *Needs attention* list; admin can assign a rider manually (`POST /admin/orders/{id}/assign-rider`, new).
- **Real "order again"** — `POST /orders/{id}/reorder` (new): copies available items into the cart, skipping unavailable ones and reporting what was skipped.
- **Receipt:** order detail shows itemised receipt (items use `name_snapshot`, so edits to the menu don't rewrite history).
- **Notifications (new table + bell):** `notifications(user_id, title, body, order_id, is_read, created_at)`. Created inside `transition_order` for: customer (every status), restaurant (new order), rider (new ready order), admin (stuck orders). The bell polls `GET /notifications?unread=1` every 10 s. Email/SMS is *out of scope*; in-app is enough.
- **Live updates:** keep polling (simple, works on any host). Optional upgrade after launch: Server-Sent Events on `/orders/stream`.

### 6.3 Money rules (keep, already tested)
Server recomputes subtotal, delivery fee (restaurant fee or barangay fee), service fee, promo discount → total, all `Decimal`, 2 dp. COD only; online payments stay *out of scope* (API rejects them). Rider pay-out becomes a setting (default ₱30 or the delivery fee, admin's choice) instead of a constant in `rider_service.py`.

---

## 7. Data model — remaining additions (one Alembic migration each)

| Change | Needed for |
|---|---|
| `notifications` table | bell, alerts |
| `promo_codes.times_used` (+ increment in checkout) and optional `expires_at`, `max_uses` | promo analytics, expired-code rule |
| `restaurants.opening_hours` (JSON text) and `busy_extra_minutes` | hours + busy mode |
| `orders.cancel_reason` (short text) | reject/cancel reasons |
| `orders.accept_by` (timestamp) | countdown + auto-cancel |
| `riders.cash_remitted` (or a `rider_remittances` table) | COD cash reconciliation |
| `app_settings` keys: `service_fee`, `rider_payout`, `order_accept_timeout_min` | admin settings |

Already present and unused/under-used: `riders.is_available`, `delivery_modes`, `categories.sort_order`.

---

## 8. Roadmap — what is left, in order

### P0 — Clean-up and safety (½ day)
- [x] Root `.gitignore`: `backend/.env`, `backend/.venv/`, `frontend/.dart_tool/`, `frontend/build/`, `frontend/android/.gradle/`, `.pytest_cache/`.
- [x] **Rotate `JWT_SECRET_KEY` and the DB password** — `backend/.env` was zipped. Commit only `.env.example`.
- [x] Replace root `PLAN.md` with this file; update `README.md` to the FastAPI + Flutter stack; move `legacy/` + `db/` to `archive/`.
- **Done when:** a fresh clone contains no secrets, no virtualenv, no browser profile. ✅ (Oct 29, 2026: DB owned by dedicated `cabago_app` role; all 38 tests green after rotation.)

### P1 — Make the three portals live (1–2 days) ← biggest win
- [x] Shared `PollingNotifier` (Oct 29, 2026: implemented as `LivePoller` in `frontend/lib/core/utils/live_poller.dart` — `Timer.periodic` with `WidgetsBindingObserver`, pauses while the tab/window is hidden, fires one catch-up tick on resume).
- [x] Owner board, rider pickups, admin orders refresh every 5–10 s (owner 6 s, rider 8 s, admin 10 s — silent reloads, always the active tab).
- [x] New-order alert for the owner (Oct 29, 2026: `SystemSound` alert + floating SnackBar + pulse border + "NEW" chip + count badge on the side rail/mobile tab row; same alert pattern on the rider pickup board).
- [x] Restaurant *Reject with reason* (Oct 29, 2026: pending cards show "Reject" which opens a reason sheet — Out of stock / Too busy / Closing soon / Other — reason travels as the cancel note into `orders.cancel_reason`).
- **Acceptance:** two browsers — customer places an order; the owner sees it within 10 s without touching anything; accepts; the customer's tracker moves. *(Oct 29, 2026: VERIFIED live — Flutter web served on `localhost:9111` (owner session) + `127.0.0.1:9111` (customer session, separate secure-storage origins); a fresh COD order for The Good Bowl appeared on the owner board in seconds (side-rail badge 1→2, "NEW" chip + pulse, 🔔 snackbar), "Accept order" clicked on the board moved it to Accepted with Clear→Preparing actions, and the customer tracker's live 5 s timeline showed Placed → Accepted. Screenshots are in the session transcript.)*

### P2 — Close the order loop (2 days)
- [x] Backend foundation (Oct 29, 2026): schema revision `b4e7a2f91c6d` (schema.sql regenerated), `notifications` service + `GET/POST /notifications*` endpoints, `accept_by` deadline set at checkout, auto-cancel maintenance loop (`api/services/maintenance.py`, started by the app lifespan, `MAINTENANCE_INTERVAL_SECONDS=0` disables), admin alert for unclaimed `ready_for_pickup` orders, reject/cancel reasons stored in `orders.cancel_reason` (PATCH status `note`, cancel body `{"reason": ...}`), `POST /orders/{id}/reorder` (clears the basket, skips unavailable dishes and reports them, 404/400 for gone/closed kitchens), checkout blocked for ownerless restaurants (`RESTAURANT_NO_OWNER`), promo `times_used`/`expires_at`/`max_uses` enforced in checkout, rider payout from `rider_payout` setting, offline riders get an empty board + `RIDER_OFFLINE` on claim, `POST /riders/me/remit` cash reconciliation, admin `POST /orders/{id}/assign-rider`, `GET /admin/riders`, `GET /admin/audit-logs`, `GET /restaurants/me/stats`, `GET /restaurants/me/reviews`, serializer fields all additive. 57 pytest cases green (19 new).
- [x] Customer **review sheet** (Oct 29, 2026: stars + comment bottom sheet on the tracker for delivered orders, `POST /orders/{id}/review`, handles `REVIEW_EXISTS`; cancel dialog also collects an optional note → `cancel_reason`). Reviews tab on the restaurant screen still pending.
- [x] Real **order again** button (Oct 29, 2026: "Order again" on delivered/cancelled cards → `POST /orders/{id}/reorder`, snackbar reports added/skipped dishes with a "Checkout" shortcut; closed/gone kitchens surface the server's 404/400 message).
- [x] Auto-cancel + no-owner toggle surfaced in the owner/admin screens. *(Oct 29, 2026: pending owner cards show "⏳ Auto-cancels at 10:42 AM if it isn't accepted" (new `OrderModel.acceptBy`); admin restaurant rows show a "No owner — checkout blocked" pill when `owner_user_id` is null.)*
- [x] Rider availability toggle respected **in the UI** (Oct 29, 2026: online/offline switch on the rider portal → `PATCH /riders/me {"is_available": v}`, optimistic flip with rollback on error, offline banner + disabled/greyed claim cards, empty board while offline; server still enforces `RIDER_OFFLINE`).
- **Acceptance:** the whole §0 story — order → accept → prepare → ready → claim → deliver → review — runs with no SQL and no page reloads.

### P3 — Dashboards (2–3 days)
- [x] Owner Overview + Reviews tabs; admin KPIs, 14-day chart (use `fl_chart`), *Needs attention*, Riders tab, Audit tab. *(Oct 29, 2026: owner Overview tab ("GET /restaurants/me/stats" tiles: orders today, delivered revenue, needs-accept, rating + status mix bars + menu health, 12 s live poll) and Reviews tab (paged `GET /restaurants/me/reviews`) added; admin Riders board (`GET /admin/riders` — availability, active runs, total delivered, COD remitted) and paged Audit log tab (`GET /admin/audit-logs`) added; *Needs attention* + admin KPIs were already done in P1; 14-day chart still pending a backend stat series — decided to avoid the `fl_chart` dependency, sparkline/hand-rolled later.)*
- [x] Customer active-order banner, favorites shelf, mobile bottom navigation. *(Oct 29, 2026: "Order #12 is on the way · Track →" banner on the dashboard polls every 10 s via `activeOrderProvider` (paths to `/dashboard/orders/:id`); favorites shelf (horizontal cards from `GET /users/me/favorites`, synced with heart toggles) added above the craving chips; bottom navigation already existed in DashShell — narrow screens now also get a floating "Basket" pill with a live item-count badge since the side basket column is desktop/tablet-only.)*
  *(Oct 31, 2026: live browser verification of the customer dashboard found — and fixed — two real bugs that had blanked the page below the hero and spammed the release console: ① the split-layout hero `Row` used `CrossAxisAlignment.stretch` inside the unbounded-height scroll column ("BoxConstraints forces an infinite height"; rethrown in release as "Null check operator used on a null value") — fixed with `IntrinsicHeight`; ② `_ActiveOrderBannerState.initState()` called `ref.invalidate` via `_refresh()` before initState finished (Riverpod forbids container work there) — first fetch now deferred through `addPostFrameCallback` like the orders screen already does. All other `initState` loaders sweep clean (they use ApiClient or deferred ref reads; `tracker.dart` already wrapped its stretch row in `IntrinsicHeight`). Re-verified live at release build: zero console errors, discovery scroll restored, chips + restaurant grid + dish row + reorder band render, favorites shelf shows "The Good Bowl · Open · 5.0 ★" after favoriting via `POST /restaurants/1/favorite`. Remaining user-facing test: the narrow-viewport floating Basket pill (screenshot tooling can't resize the viewport).)*
- **Acceptance:** every number on a dashboard matches a SQL count (spot-check 3 per role).

### P4 — Design & motion pass (1–2 days)
- [x] Add `Motion` tokens; `CustomTransitionPage` for all routes per §3b; Hero on restaurant photos; skeleton loaders; reduced-motion switch. *(Oct 31, 2026: `Motion` fast/base/slow tokens in `app_tokens.dart`; `page_transitions.dart` pages wired to every route — landing/login/register fade-up, restaurant+checkout slide-right, tracking fade-through with the slow token, shells/portals fade-through; Hero tag `restaurant-photo-:id` on discover cards ↔ restaurant header; hand-rolled shimmer + skeleton widgets (grid/rows/panel) in `state_views.dart` replacing spinner loads on discover, orders, restaurant menu, owner, admin, rider, landing featured, profile addresses; tracker dots now fill in after mount (AnimatedContainer + AnimatedSwitcher, slow token); Reduce-motion switch on the profile screen (`MotionPrefs` persisted via `shared_preferences`, gated with `MediaQuery.maybeDisableAnimationsOf` — collapses transitions, shimmer sweep and hover lifts); admin + owner tab switches cross-fade via AnimatedSwitcher (fast) — rider omitted (its tab body is a collection-if chain inside a Column; restructuring risk > value). Analyzer clean, release rebuild verified live: dashboard/restaurant/tracking routes boot with zero console errors.)*
- [x] Role accent chips; contrast/scrim fix; 44 px tap targets; remove or hide the fake Google buttons. *(Oct 31, 2026: role accent colors + `roleAccent()` in `app_colors.dart` (customer orange / restaurant green / rider blue / admin charcoal) feeding `UserChip`'s avatar; auth visual copy (eyebrow/headline/copy params were dead) now renders over the photo with a deepened scrim (0x33→0xD9 at stops [0.3, 1.0]) for ≥4.5:1; heart + `RoundIconButton` hit areas ≥44 px with Semantics labels, craving chips minHeight 44; fake "Continue/Sign up with Google" buttons and dividers removed from login + register.)*
- **Acceptance:** Lighthouse/Flutter accessibility check shows no contrast failures; no jank (60 fps) on the discover → restaurant transition. *(Analyzer clean; live Lighthouse/visual A-B sweep still open — browser screenshot blocked while the desktop window isn't shown. Fearless-followup item.)*

### P5 — Marketplace extras (pick 2-3)
- [x] Image upload UI for dishes/restaurants (picker → `POST /uploads` → URL). *(Nov 3, 2026: `file_picker` 13.x (static API, async `readAsBytes`), `ApiClient.uploadBytes` (web-safe multipart), `core/utils/image_upload.dart` helper; owner settings "Storefront photo" card + dish-dialog photo row (sends `image_url` only when changed); 5 MB + ext validation mirrors backend. 10 new pytest cases cover uploads validation/storage.)*
- [x] Notifications bell + table (§6.2). *(Nov 3, 2026: `NotificationsBell` in all four shells (customer sidebar + bottom nav + discover header, owner sidebar + mobile row, rider AppBar, admin topBar) — one polling instance per shell (`poll:false` elsewhere), 15 s unread poll + post-frame first fetch; panel dialog with mark-all/row-open, row always `markRead` before navigating to the order. Live-verified: badge 1 → tap row → `POST /notifications/2/read` → `#/dashboard/orders/12` → unread 0.)*
- [x] Opening hours + busy mode. *(Nov 3, 2026: owner settings gained Storefront hours (free-text schedule) + Busy mode (0–180 min slider, server-validated `ge=0 le=180`) cards with per-card save feedback; PATCH whitelist test added. "hours parser" deferred — field ships as readable text by design.)*
- [ ] Rider zones (assign riders to barangay groups; show nearest first). *(P5 optional pick — deferred; P6 next.)*
- [x] Promo `times_used`/expiry. *(Oct 29, 2026: enforced at checkout + admin create accepts `max_uses`/`expires_at`.)*

### P6 — Hardening & ship (2 days)
- [ ] Move the login rate-limiter to Redis **or** run a single worker (documented).
- [x] Production env: `ENV=production`, explicit `CORS_ORIGINS`, HTTPS, `PUBLIC_BASE_URL`. *(Nov 4, 2026: config.py fail-fast guard + README section)*
- [ ] Flutter web build + hosting; Android APK build for riders/owners (the Android project already exists). *(APK build blocked by DNS; README section written)*
- [x] Automated Flutter widget/integration tests for the 3 critical flows (login, checkout, owner accept). *(Nov 4, 2026: frontend/test/critical_flows_test.dart, 5/5 pass)*
- [x] Backups: nightly `pg_dump`; restore rehearsed once. *(Nov 4, 2026: scripts/backup.py + pg_dump→scratch→verify→drop rehearsed)*
- [x] Seed/reset script for demos (`python seed.py --reset`). *(Nov 4, 2026: --reset flag + production refusal, rehearsed)*
- **Acceptance:** fresh machine → working system in < 10 minutes following the README.

---

## 9. Non-functional commitments

| Area | Commitment |
|---|---|
| Security | JWT + role guards (done), cross-tenant 404s (done), no client-trusted prices (done), rotate secrets (P0), HTTPS + explicit CORS in prod |
| Privacy | Restaurant sees customer first name + barangay; full phone/address only to the assigned rider |
| Performance | List endpoints paginated (done); owner/rider polls ≤ 1 request per 5–10 s each; indexes on `orders(status)`, `orders(restaurant_id)` (done) |
| Responsive | 360 px → 1440 px; breakpoints 700 / 960 |
| Language | English UI; keep strings in one file so Bisaya/Filipino can be added later |
| Availability | Single FastAPI process + Postgres is enough for Cabadbaran-scale; documented scale-out path |

---

## 10. Test checklist before every demo

1. `pytest` green (38+ tests; add tests for auto-cancel, reorder, reject reason, notifications).
2. Register → address in a deliverable barangay → try a non-deliverable one → rejected.
3. Add from restaurant A, then B → conflict dialog; "Keep my basket" truly keeps it.
4. Checkout with a promo; verify totals; double-tap *Place order* → still one order.
5. Owner (second browser) sees it **without refresh**; reject once with a reason, accept another.
6. Rider (third browser) claims; a second rider's claim fails cleanly; pick up → deliver.
7. Customer tracker moves live; review is allowed only after delivery and only once.
8. Admin overview numbers match; force-status writes an audit row.
9. Customer opening `/admin`, `/owner`, `/rider` is redirected home; owner A cannot open owner B's order (404).
10. Kill the API → the app shows "Can't reach the CabaGo server", not a blank screen.

**5-minute demo script:** landing → register → order from *The Good Bowl* with `HELLOCABA` → owner accepts on a second screen → rider claims and delivers on a phone → customer leaves a review → admin dashboard shows the order, revenue and audit entry.

---

## 11. Out of scope (stays out)
Real online payments (GCash/Maya/cards), maps with live GPS tracking, push notifications/SMS/email, multi-city, AI features, native store releases. The design leaves room for each (payments table, notification table, barangay-based zones).

---

## 12. Definition of done
Every button a user can see either works against the database or is not on the page — and each of the four roles can complete its full loop, live, with no SQL, no manual refresh and no developer in the room.
