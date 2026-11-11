# Threat Model — CabaGo (handout Appendix B)

One row per protection in §12, plus the attacks named in the handout's
example table. **C / I / A** is the CIA-triad part each defence mainly
protects.

| # | Threat | Vulnerability | Countermeasure | CIA | How I tested it |
|---|---|---|---|---|---|
| 1 | Attacker guesses passwords | Unlimited log-in attempts | Seeded progressive lockout: 3 failures → 21 s, 6 → 42 s, 9 → 84 s. The counter lives in `login_attempts` **on the server**, so reloading or clearing cookies does not help | A (and I) | Failed 3 times, got `429 ACCOUNT_LOCKED` with the remaining seconds; the correct password was still refused while locked |
| 2 | Attacker sprays one account from many machines | No cross-account limit | IP blocking: 12 failures from one IP inside 10 minutes (across **any** account) blocks that IP for 10 minutes | A | 12 failed log-ins with 12 different usernames → the IP row appeared with `failures >= 12` and the next request was refused with `IP_BLOCKED` |
| 3 | Attacker injects SQL | User input joined into SQL | Every query goes through SQLAlchemy parameters — no string is ever built from user input. Filters are `select(...).where(column == value)` | C, I | Typed `' OR '1'='1` as the username: the query returned an ordinary "Invalid username or password", no SQL error and no login |
| 4 | Attacker steals a session | Long-lived sessions, no idle timeout | 15-minute access token, 30-day refresh token, 6-minute idle timeout with a warning at 5 minutes; log-out clears both tokens server-side and locally | C, I | The refresh token only works on `/auth/refresh`; an access token sent there is refused with 401 |
| 5 | Attacker steals a password from the database | Passwords stored as plain text | bcrypt (cost 12) for passwords, answers and OTPs. The digest is one-way — the database never holds a readable secret | C | Read the `users` table: only `password_hash` values; the seeded accounts' hashes differ from the password and the API still accepts the real password |
| 6 | Attacker reads a sensitive field in the database | Personal data stored as plain text | Contact number encrypted with **AES-256-GCM** (random nonce per row). The plain column holds only `+63•••••1234` | C | Read the row: `phone_ciphertext` holds no readable number and `phone` is masked; the owner still gets the real number from `/auth/me` |
| 7 | Attacker finds a code by reading the database | One-time codes stored as plain text | Codes are bcrypt-hashed like passwords, bound to a purpose (`register` / `login` / `reset`), an expiry and an attempt counter | C | The `otp_codes` table holds only hashes; a used code is refused when replayed |
| 8 | Attacker reads a security answer from the database | Answers stored as plain text | Answers are lowercased then bcrypt-hashed, so "Bantay" and "bantay" both match but the database reveals nothing | C | The `security_answers` table holds hashes only; the recovery flow still accepts the right answer in any case |
| 9 | Attacker reuses an old password | No password history | The last **3** password hashes are kept; reusing any of them is refused with `PASSWORD_REUSED` | I | Changed the password, then tried the old one: refused with `PASSWORD_REUSED` |
| 10 | Attacker automates registration | No bot protection | CAPTCHA on registration, log-in and forgot-password — verified **on the server**, plus a hidden honeypot field that refuses a filled form | A | Deleted the CAPTCHA in the browser tools and submitted: the server still refused. Filled the hidden field: the request was refused |
| 11 | Attacker uses CSRF against a logged-in user | No token check | The API is stateless and token-based (the browser never attaches a session cookie), so a cross-site form post carries no credential. `OPTIONS` is answered by CORS, which only allows the configured origins | I | The `X-CSRF` style attacks have no cookie to ride on; CORS preflight from an unknown origin is refused |
| 12 | Attacker learns whether an account exists | Different messages for "no such user" and "wrong password" | One message for both: `Invalid username or password.` The same message, code and status come back in every case, and the recovery flow says "If that account exists, we sent a reset code" | I (privacy) | Compared the two answers side by side: byte-for-byte the same message and status |
| 13 | Attacker injects script into the dashboard | Log data printed raw | Flutter renders every value as text (never HTML), and the dashboard truncates and escapes by construction. The server also sends `Content-Security-Policy` and `X-Content-Type-Options: nosniff` | I | Put `<script>alert(1)</script>` in the username field; the dashboard shows it as literal text and no alert fires |
| 14 | Attacker frames the app | No framing protection | `X-Frame-Options: DENY` and `frame-ancestors 'none'` on every response | I | Checked the response headers on `/health` |
| 15 | Attacker exfiltrates data through a browser | Referrers and permissions leaking | `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy` (no camera/mic/geo), `Strict-Transport-Security` on HTTPS | C | Read the headers back |
| 16 | Attacker finds secrets in the repository | Keys committed to Git | `.env` is gitignored; only `.env.example` with fake values is committed. The encryption key comes from the environment | C | `git ls-files` shows no `.env`; `grep` over the history finds no real secret |
| 17 | Attacker reads a stack trace | Verbose errors | One JSON envelope for every error; the real message goes to the log file, never to the client | I | Broke the payload on purpose: the client saw "Please fix the highlighted fields", with no traceback |
| 18 | Attacker deletes the logs | The dashboard can modify the log | The log is **append-only** in the application: there is no UPDATE or DELETE anywhere, and the dashboard exposes only GETs. Every admin visit is itself logged (`ADMIN_VIEWED_DASHBOARD`), and a refused visit is logged as `ADMIN_ACCESS_DENIED` | I, A | Grepped the API for delete/update on the log table — none. Opened the dashboard as an admin: the visit appeared in the log |
| 19 | Attacker intercepts traffic | Plain HTTP | HTTPS is terminated by the proxy in front of the app; `Strict-Transport-Security` is sent on HTTPS and the production config refuses to boot without `PUBLIC_BASE_URL` starting with `https://` | C | Booting with `ENV=production` and a non-HTTPS public URL is refused with a message naming the fix |
| 20 | Attacker replays a one-time code | Code reusable | Single use (marked used on success), 4-minute expiry, 3 wrong entries cancel it, and requesting a new code cancels the previous one | I | Entered the right code twice: the second attempt was refused. Entered 3 wrong codes, then the right one: refused |

---

## Notes on the seed

Every timer and threshold above comes from student number **241-00864**
(D1 = 6, D2 = 4) and lives in `backend/api/core/seed_values.py`:

- lockout tiers **21 s / 42 s / 84 s**
- OTP expiry **4 minutes**
- IP block threshold **12** failures in 10 minutes
- idle timeout **6 minutes**
- username **6–20** characters, password **8+**, name fields **max 24**
- authentication questions **Q5, Q8, Q2**
