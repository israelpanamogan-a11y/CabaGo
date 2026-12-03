# CabaGo — Secure Registration, Authentication and Monitoring System

**Course:** IT 107 · Information Assurance and Security 1
**Student number:** 241-00864
**System name (prospect name):** CabaGo — food delivery for Cabadbaran City

---

## 1. System Proposal (handout Appendix A)

| Field | Answer |
|---|---|
| **System name** | CabaGo — food delivery for Cabadbaran City, Agusan del Norte |
| **Who uses it** | Customers order food from local restaurants; restaurant owners accept and prepare the orders; riders pick up and deliver them; admins keep the operation running. |
| **What it stores** | Personal data (name, ID number, birthdate, address, email, contact number), authentication data (password hash, three security-question hashes, one-time codes), order data (items, totals, COD amounts, delivery address) and security logs (login events, IP addresses, user agents). |
| **Why the account needs protecting** | A CabaGo account ties a person's real name, home address, contact number and payment (cash on delivery) to their order history. Anyone who can sign in as someone else can see where they live, what they eat and how much they spend — and can order food charged to their name. |
| **Sensitive field to encrypt (protection 13)** | **Contact number** — encrypted with AES-256-GCM before it is stored. The plain `users.phone` column keeps only a masked hint (`+63•••••1234`); the readable value is decrypted only when the owner asks for their own profile. |

### System fields (handout §4.2)

Four fields beyond the core set, of three different kinds:

| Field | Kind | Required? | Rule | Error message |
|---|---|---|---|---|
| **Contact Number** | formatted number | Required | 11 digits, starts with `09` (or `+63` + 9 digits) | `Contact number must be 11 digits and start with 09.` |
| **Cuisine Preference** | dropdown | Optional | One of: Filipino, Ilocano, Bisaya, Pampanga-style, None — the server rejects anything else | `Please select a valid cuisine preference.` |
| **Allergies / Restrictions** | free text | Optional | Letters, commas and spaces only; at most 100 characters | `Allergies may contain letters, commas and spaces only.` |
| **Delivery Landmark** | free text | Optional | Letters, digits, spaces and hyphens; 3–100 characters | `Delivery Landmark may contain letters, digits, spaces and hyphens only.` |

The contact number is a **formatted number** (like the handout's PhilHealth example), the cuisine preference is a **dropdown** whose value is re-checked on the server, and the two free-text fields cover **free text**. The dropdown rule exists because anyone can edit a dropdown with the browser tools — CabaGo re-checks it in `core/validators.py`.

---

## 2. Seed table (handout §2.2)

Student number **241-00864** → **D1 = 6** (second-to-last digit), **D2 = 4** (last digit).

| Parameter | Formula | Mine |
|---|---|---|
| Min username length | 6 + (D1 mod 3) | **6** |
| Max username length | 16 + (D2 mod 5) | **20** |
| Min password length | 8 + (D2 mod 4) | **8** |
| Max length of each name field | 20 + D2 | **24** |
| Failed log-ins before "Forgot Password?" appears | 2 + (D1 mod 2) | **2** |
| Lockout tier 1 (seconds) | 15 + D1 | **21** |
| Lockout tier 2 (seconds) | 30 + (2 × D1) | **42** |
| Lockout tier 3 (seconds) | 60 + (4 × D1) | **84** |
| OTP expiry (minutes) | 3 + (D2 mod 3) | **4** |
| Idle session timeout (minutes) | 5 + (D1 mod 5) | **6** |
| IP block threshold (failures in 10 min, any account) | 8 + D2 | **12** |
| Auth question A | Q[(D2 mod 8) + 1] | **Q5** — What street did you live on in Grade 1? |
| Auth question B | Q[((D2 + 3) mod 8) + 1] | **Q8** — What dish did you cook for the first time? |
| Auth question C | Q[((D2 + 5) mod 8) + 1] | **Q2** — Who was your best friend in elementary school? |

Every one of these numbers lives in **one file** — `backend/api/core/seed_values.py` — and the API, the Flutter client and the documentation all read from it, so nothing can drift.

**Live values used by the app**

| Where | Value |
|---|---|
| Username | 6–20 characters, letters and digits, must start with a letter |
| Password | 8–64 characters, at least one letter and one number, Weak/Medium/Strong meter |
| Name field | 2–24 characters, letters only, Title Case, no double spaces, no three identical letters in a row |
| Lockout | 3 failures → 21 s · 6 → 42 s · 9 → 84 s |
| OTP | 6 digits, 4-minute expiry, 3 wrong entries cancel it, 60 s resend cooldown, 3 resends per 15 min |
| IP block | 12 failures from one IP in 10 minutes → that IP is blocked for 10 minutes |
| Idle timeout | 6 minutes (warn at 5) |
| Questions | Q5, Q8, Q2 — answered identically by the four demo accounts |

---

## 3. How to run it

```powershell
# 1 - API on :8000
cd backend
.\.venv\Scripts\alembic.exe upgrade head
.\.venv\Scripts\python.exe seed.py
.\.venv\Scripts\python.exe run.py

# 2 - the Flutter app
cd ..\frontend
flutter run -d chrome --web-port 9111
```

**Demo accounts** (all pre-verified, so they can sign in straight away):

| Role | Username | Password | Email (inbox) |
|---|---|---|---|
| Customer 1 | customer01 | Customer12345! | hibikitsukigima+customer1@gmail.com |
| Customer 2 | customer02 | Customer23456! | hibikitsukigima+customer2@gmail.com |
| Restaurant owner | owner01 | Owner12345 | hibikitsukigima+owner@gmail.com |
| Rider | rider01 | Rider12345 | hibikitsukigima@gmail.com |
| Admin | admin01 | Admin12345 | admin@cabago.ph |

**Security answers for every demo account** (so the recovery flow can be shown live): *Rizal Street* (Q5) · *Sinigang* (Q8) · *Maria Santos* (Q2).

**Where the one-time codes go.** With SMTP configured the code is emailed. Without it (the usual laptop setup) the API writes the message to `backend/outbox/` **and** returns it as `dev_code` in the response — development mode only, never in production. That keeps the demo honest without weakening a deployed system.

**Monitoring script**

```powershell
cd backend
.\.venv\Scripts\python.exe scripts\monitor.py
```

Scans the last 24 hours of the activity log, writes the findings to `security_flags` and prints a report.

---

## 4. What was built (handout checklist)

| Criterion | Where it lives |
|---|---|
| F1 Registration | `api/schemas.py` → `RegisterRequest`, `api/core/validators.py`, `api/services/auth_service.py:register` |
| F2 Privacy Notice + consent | `frontend/lib/features/auth/screens/privacy_notice_screen.dart`, `users.privacy_consent_at` |
| F3 Email OTP | `api/services/otp_service.py`, `api/services/email_service.py` |
| F4 Log-in + lockout | `api/services/lockout_service.py`, `frontend/.../login_screen.dart` |
| F5 Forgot / change password | `api/services/security_service.py`, `frontend/.../forgot_password_screen.dart` |
| F6 CAPTCHA | `api/core/captcha.py`, `api/services/captcha_service.py`, `frontend/.../auth_widgets.dart` |
| F7 Alert emails | `api/services/email_service.py:send_lockout_alert` |
| F8 Monitoring dashboard | `api/routers/security_admin.py`, admin **Security** tab |
| F9 Monitoring script | `backend/scripts/monitor.py` |
| S1–S13 protections | `api/core/encryption.py`, `api/core/security_headers.py`, `api/services/activity_log.py`, `api/core/seed_values.py` |

---

## Signature

Prepared by: **Israel Panamogan**

Student number: **241-00864** (D1 = 6, D2 = 4)

Signature: ______________________________________

Date: **4 December 2026**

Instructor's decision: ☐ Approved    ☐ Revise and resubmit

Instructor signature and date: ______________________________________

---

*See also: `THREAT_MODEL.md`, `DESIGN_DECISIONS.md`, `PRIVACY_NOTE.md`, `ERROR_MESSAGE_MAPPING.md`, `DEVELOPMENT_JOURNAL.md`.*
