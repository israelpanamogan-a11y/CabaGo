# Design Decisions — CabaGo (handout §12 "Your call")

Every "Your call" in the handout, answered with the reasoning.

---

## 1. Which hashing algorithm?

**bcrypt** (cost 12), via the `bcrypt` package.

*Why:* the handout asks us to choose and justify. bcrypt was designed
specifically for passwords: it is deliberately slow, it salts each hash
automatically (so two users with the same password get different
hashes), and it has a cost factor we can raise as hardware gets faster.
Its cost is paid only when a password is checked, not on every request,
so it costs nothing at runtime.

*Alternatives considered:* **SHA-256** is far too fast — a GPU can try
billions of guesses per second, which is the opposite of what we want.
**MD5** and **SHA-1** are broken for collisions and must never be used
for passwords at all. **Argon2** is the modern best choice and would be
my pick for a greenfield project, but bcrypt is already battle-tested,
ships with a simple API, and the rest of the project already used it —
switching would have bought very little for this project.

*Where it is used:* passwords, security-question answers and one-time
codes — everything that is only ever **compared**, never displayed.

---

## 2. Why must security answers be hashed?

Because an answer is a password in disguise.

Someone who reaches the database (a stolen backup, a SQL injection, an
over-broad admin account) can read every account's password hash, but
bcrypt is deliberately slow to reverse — the work factor makes an
offline attack on a million hashes impractical. A security answer stored
as plain text, by contrast, is readable immediately. And security
answers are *weak* by design: "Rizal Street" or "Sinigang" are
guessable from a person's public life, so they must never be stored
where a leak can read them.

*Implementation detail:* answers are lowercased **before** hashing, so
"Bantay" and "bantay" both match — a person should not be locked out
for typing their capital letters differently. The hint the user sees
("What street did you live on in Grade 1?") is fine to store; the
answer is not.

---

## 3. Does a failed CAPTCHA count as a failed log-in?

**No.**

*Why:* the CAPTCHA answers a different question. It stops a *bot*, while
the lockout stops a *guess*. If a wrong CAPTCHA also counted as a failed
log-in, a single person mistyping the code five times in a row would
lock their own account for 84 seconds — and worse, an attacker could
deliberately fail the CAPTCHA to lock a victim's account (denial of
service). The two counters stay separate:

| Event | Account counter | IP counter |
|---|---|---|
| Wrong CAPTCHA | not counted (logged as `CAPTCHA_FAILED`) | not counted |
| Wrong password | **counted** | **counted** |

A wrong CAPTCHA is still written to the activity log, so the monitoring
dashboard can show a burst of CAPTCHA failures as a bot signature.

---

## 4. Is disabling the back button enough to protect a page?

**No — and that is exactly why the protected pages do not rely on it.**

*Why:* the browser's back button is a *client-side* convenience. The
server has no idea whether the user pressed Back, typed a URL, or opened
a bookmark. Any page whose security depends on the back button being
disabled has no security at all — the attacker simply opens the URL
directly.

*What protects the pages instead:*

- The OTP step is **server-side state.** A log-in creates no session at
  all; only `POST /auth/login/verify` with the emailed code creates one.
  Typing the dashboard URL before that returns nothing to look at.
- The Change Password page is only reachable with a **reset code** that
  was emailed after the security question was answered correctly.
- The monitoring dashboard and its data endpoint both check for an
  **admin** session; a normal user gets `403` and the attempt is logged
  as `ADMIN_ACCESS_DENIED`.
- The monitoring script (`scripts/monitor.py`) is a command-line program
  outside the API's routes — opening it in a browser shows
  "Not Found".

---

## 5. How does the verified user reach Change Password?

**Through a one-time reset code that only the server can confirm.**

*Why:* any "you are logged in, so you may change your password" step
would be open to anyone who can reach that URL. So the flow is:

1. `POST /auth/forgot-password` — username + CAPTCHA + the answer to one
   of **their own** three registered questions. A wrong answer counts
   toward the same lockout as a wrong password.
2. The server emails a 6-digit **reset code** and stores only its hash,
   bound to that account, with a 4-minute expiry.
3. `POST /auth/change-password` — the code + the new password. The code
   is verified server-side and marked used, so the reset cannot be
   replayed.

Only then is the new password accepted. The server remembers that steps
1–3 were completed by holding the code itself — there is no session
cookie to steal and no URL parameter to guess.

---

## 6. Should the database account be allowed to delete log rows?

**No. The application never deletes a log row, and the database account
should not be able to either.**

*Why:* the log is the evidence. If the same account that writes the log
can also erase it, the log proves nothing — anyone who can reach the
database can also clean up after themselves. The handout asks this
question explicitly because it is the difference between "we log
things" and "we log things *and can prove* we log things".

*What we do today:*

- The application exposes **no** UPDATE or DELETE against `activity_log`.
  The dashboard is read-only by construction: it only issues GETs.
- Every admin view of the dashboard is itself written to the log
  (`ADMIN_VIEWED_DASHBOARD`), and every refused attempt is written too
  (`ADMIN_ACCESS_DENIED`). Watching the logs is logged — that is
  accountability.
- The monitoring script only ever **inserts** into `security_flags`.

*What a production deployment should add* (recorded here as the
recommendation, not silently skipped): a Postgres role for the app
without `DELETE` on the log tables, e.g.

```sql
REVOKE DELETE ON activity_log FROM cabago_app;
```

and a separate, tightly-scoped role for whoever is allowed to archive
old rows after the retention window. That is a deployment step rather
than an application change, so it belongs in the deployment notes
rather than in code.

---

## 7. Should the monitoring script run automatically?

**Yes — every 15 minutes — and on the demo laptop it is run by hand.**

*Why:* the script scans the last 24 hours of the log, so running it
every 15 minutes means a new attack pattern is noticed within a quarter
of an hour, and the "already flagged today" check keeps the same
finding from being written twice.

*How to schedule it:*

**Windows Task Scheduler**

```
Program:  C:\...\backend\.venv\Scripts\python.exe
Arguments: C:\...\backend\scripts\monitor.py
Start in: C:\...\backend
Trigger:  Daily, repeat every 15 minutes
```

**Linux / macOS (cron)**

```
*/15 * * * * cd /path/to/backend && .venv/bin/python scripts/monitor.py >> logs/monitor.log 2>&1
```

*Why the script is not reachable from the browser:* it lives in
`backend/scripts/`, which the API never mounts as a route, and it is a
command-line program. Opening `scripts/monitor.py` in a browser returns
"Page Not Found" — the server does not serve source files.

*Why "every 15 minutes" and not "every minute":* the script's window is
24 hours and its duplicate check is per day, so a minute's cadence would
re-scan the same data for no extra insight while still writing to the
database. Fifteen minutes matches the handout's own suggestion and keeps
the load negligible.

---

## 8. Why is the contact number encrypted, but the address not?

*Why the number:* the contact number is the field the handout's example
uses for protection 13 — it is a **sensitive personal information** item
under RA 10173, it is not needed in bulk by the application, and it is
the field most likely to be exposed by a stray database dump or an
over-broad query. Encrypting it with AES-256-GCM means a dump shows
`gAAAAA...` instead of a phone number.

*Why the address is not:* the delivery address must be **readable** by
the riders assigned to the order, and it is needed on every order
lookup — encrypting it would mean decrypting rows during a hot path and
would not make the data any safer (the application still decrypts it to
show it). The handout itself frames this: *encryption is right for data
you must show again*; the address is on the order, not on the account,
and is protected by the order's access rules instead.

*Hashing vs encryption, in one line:* passwords, answers and OTPs are
**hashed** (one-way, only ever compared); the contact number is
**encrypted** (reversible, because the owner has to see it again). Both
use a random nonce, so the same contact number never encrypts to the
same ciphertext twice.

---

## 9. Why store a blind index next to the encrypted number?

*Why:* so the server can still answer "is this the same contact
number?" without decrypting every row. A blind index is a deterministic
HMAC-SHA256 fingerprint — the same input always gives the same
fingerprint, but the fingerprint cannot be turned back into the number.

*Why a separate key:* the blind index **must** be deterministic; the
encryption **must not** be. Using one key for both would leak equality
between rows (two identical ciphertexts would mean two identical
numbers), so `FIELD_ENCRYPTION_KEY` and `FIELD_INDEX_KEY` are separate
secrets.

---

## 10. Why does the log-in send a one-time code as well as asking for the password?

*Why:* the handout's §6.1 requires a code at log-in, and it is worth it:
a password can leak (a shared laptop, a shoulder-surfer, a reused
password from another site). The emailed code proves the person
requesting the session can read that inbox. It also gives us a clean
place to attach the **security alert emails** — we know the address is
real before the account is used.

*Why it does not replace the password:* the code is the second factor,
not the first. Both must be correct.

---

## 11. Why does the registration form not sign the user in?

*Why:* the handout (§6.1) says the registration code "activates the
account" and "until verified, it cannot log in". So registration
creates the account but issues **no session**; the account stays
unusable until the emailed code is accepted. That also stops a
sign-up form from being used to create a throw-away account that is
never verified — the database only ever receives addresses that the
owner proved they can read.
