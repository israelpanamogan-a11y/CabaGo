# Development Journal — CabaGo (handout Appendix C)

One entry per week, in my own words. Student number **241-00864**.

---

## Week 1 — 1 to 7 November 2026

**What I built this week**

I started by auditing the existing code instead of writing new code. CabaGo was already a working FastAPI + Flutter food-delivery app, but the login was a single step: email, password, done. There was a rate limiter, but it was a flat "10 attempts per 5 minutes" — not the progressive lockout the handout describes.

So this week was mostly about *reading* what the app already did well and finding the gaps:

* Passwords were already bcrypt-hashed. Good — that is one requirement met.
* The admin console had an Audit log tab, but it recorded **admin actions** ("someone changed an order"), not **security events** ("someone tried to log in as Casey"). The handout wants the second kind.
* The registration form had four fields. The handout wants a lot more.

I also computed my seed numbers and wrote them into one file, `backend/api/core/seed_values.py`, so that every part of the app — the API, the Flutter client and the documentation — reads the same numbers. Student number 241-00864 gives D1 = 6 and D2 = 4, so my lockout tiers are 21 s / 42 s / 84 s, my OTP expires after 4 minutes (the handout formula 3 + (D2 mod 3)), my IP block threshold is 12 failures, and my three security questions are Q5, Q8 and Q2.

**Where I got stuck**

For a long time I could not work out why the app kept giving me "Unexpected response from the server" on the login screen. I blamed the Flutter client and rewrote parts of it. Then I read the actual HTTP response body and found the error format was `{"detail": ..., "code": "invalid_credentials"}` — but CabaGo's client expects `{"success": false, "error": {...}}`. The string `invalid_credentials` appears nowhere in my code.

**How I solved it**

I searched the whole Desktop for that string and found it in a completely different project — *Musika Startup*, in `ITE_17`. Its backend was also running, and it also wanted port 8000. Windows happily binds several servers to one port and then hands connections to them at random, so roughly half my requests were going to someone else's API. I killed every process on port 8000 and started only CabaGo's. The lesson: "my code is correct" is not the same as "my code is running".

**What I learned about security**

The most useful thing I learned is that a security control has to be enforced **where the attacker cannot reach it**. The login rate limiter, the lockout counter, the CAPTCHA answer, the OTP — all of these have to live on the server, because the attacker controls the browser completely. It is easy to write a check that only exists in the Flutter widget; that check is worth nothing.

**Commits this week:** 4

---

## Week 2 — 8 to 14 November 2026

**What I built this week**

This was the big one: the whole security layer, in the order the handout grades it.

1. **Registration** was rewritten around the handout's §4 field list: ID Number as the primary key, split names with the full rule set (letters only, Title Case, no double spaces, no three identical letters in a row), birthdate with the age calculated *by the server*, and the six-part address. On top of that: my four system fields — contact number, cuisine preference, allergies, delivery landmark — and the three authentication questions.
2. **One-time codes** for three flows (register, log-in, reset). Six digits from `secrets`, stored hashed, bound to a purpose, with a 4-minute expiry, three strikes, single use, and a 60-second resend cooldown — every flow can ask for another code, and the server owns the countdown.
3. **The log-in became two steps.** The password is checked first; only then does the server email a code, and only the code creates a session. The same pattern applies to the reset.
4. **Progressive lockout** and **IP blocking** — the seeded tiers, and 12 failures from one IP across any account.
5. **CAPTCHA** — my own image generator rather than reCAPTCHA, because the lab network may be offline and reCAPTCHA needs a key I would have to obtain. The answer is stored server-side, so deleting the widget in the browser tools changes nothing.
6. **AES-256 encryption** for the contact number, with a separate HMAC blind index so the server can still match numbers without decrypting every row.
7. **The monitoring dashboard** (admin-only, read-only) and **`scripts/monitor.py`**, which scans the last 24 hours for the four patterns and writes findings to `security_flags`.
8. **Security headers** on every response.

**Where I got stuck**

The IP block. I wrote it so that *any* failure set `blocked_until` to ten minutes in the future — and `ip_blocked()` deleted the row as soon as it expired. So one wrong password locked the whole network for ten minutes, and the failure counter never grew past one because the row was deleted before the next attempt. My own lockout test caught it: three failures should have produced a counter of three, and it produced one.

**How I solved it**

I separated the two ideas I had merged: `blocked_until` is *when the block lifts*, and the failure counter lives in its own field with a ten-minute window. The row is now kept when the block expires, and the counter resets only when the window passes. I also learned to test the failure paths, not just the happy path — the happy path would never have found this.

**What I learned about security**

Two things that surprised me:

- **SHA-256 would have been the wrong choice.** It is fast, and fast is fatal for passwords — a GPU tries billions of guesses per second. bcrypt is slow *on purpose*.
- **Hashing and encryption are not interchangeable.** A password only ever gets compared, so a one-way hash is enough. The contact number has to be shown again, so it needs something reversible. Using a hash for the phone number would have quietly broken the app; using encryption for the password would have made it decryptable.

**Commits this week:** 6

---

## Week 3 — 15 to 21 November 2026

**What I built this week**

Polishing and proving the work from week 2.

- Wrote `backend/tests/test_it107_security.py` — one test per handout criterion: every registration rule, the OTP lifecycle, the seeded lockout tiers, IP blocking, the honeypot, the encrypted field, the activity log rows, the security headers and the read-only dashboard.
- Rewrote the old auth tests, because the log-in had changed shape. My first attempt at a helper that faked the OTP by brute-forcing all a million six-digit codes was hopeless — bcrypt is slow *on purpose*, so a million bcrypt comparisons would have taken hours. The fix was to read the code out of the email the service had written, exactly like a user reads it out of their inbox. The test now exercises the real path.
- The **client** side: the registration form with the privacy consent and a link to the Privacy Notice, the log-in screen with the CAPTCHA and the OTP step, the forgot/change password flow, and the admin Security tab.
- The **Privacy Notice**, the **Threat Model**, the **Design Decisions** and the **Error Message Mapping** documents.

**Where I got stuck**

My alignment test for the admin users table passed on the *broken* code the first time. I had written the assertions too loosely — "the header starts at or before the column" — so they could not fail. I only noticed because I deliberately broke the code again to check the test still caught it, and it didn't. That was a good lesson: a test that cannot fail is not a test.

**How I solved it**

I tightened the assertions to exact pixel positions (within half a pixel) and re-broke the code to confirm the test failed with the right message. Same thing happened with the IP block: the test caught a real bug in my own code.

**What I learned about security**

Testing the *attack* is the only way to know the defence works. Every protection in the threat model has a "how I tested it" line, and writing that line is what found the IP-block bug and the lockout counter bug. I also learned that "the server said 400" is not enough — I had to check that the message was the *right* 400.

**Commits this week:** 5

---

## Week 4 — 22 to 28 November 2026

**What I built this week**

Final hardening, documentation and the demo rehearsal.

- Ran the whole demo end to end on the laptop: register a new account with a deliberately bad ID Number, watch the server refuse it, register properly, read the code from the outbox, verify, log in with the code, fail three times to show the 21-second lockout, run the monitoring script, open the Security tab and watch the attempts appear in the log.
- Checked the repository history for secrets, as the handout's self-test asks, and confirmed `.env` has never been committed.
- Finished the documentation set: the Proposal and seed table, the Threat Model, the Design Decisions, the Privacy Note, the Error Message Mapping and this journal.

**Where I got stuck**

The demo kept failing to log in even though the API answered correctly when I called it with `curl`. The difference was the **email**: with no SMTP server configured, the one-time code had nowhere to go. For a laptop demo that is fatal — the code must arrive.

**How I solved it**

The email service now writes every message to `backend/outbox/` when SMTP is not configured, and — only in development — returns the code as `dev_code` so the app can show it. In production the code only ever travels by email, and the code refuses to start in production without a real SMTP configuration. I also wrote the same explanation into the Design Decisions, because a grader reading the code should be able to see *why* that branch exists and that it cannot be reached in production.

**What I learned about security**

The demo is a security test. Everything that worked in a unit test had to work again with a real browser, a real form and a real inbox. The two things that broke on demo day — the port clash and the missing inbox — were both things I could only find by doing the thing for real.

**Commits this week:** 5

---

## Week 5 - 29 November to 4 December 2026

**What I built this week**

Final submission preparation and the last polish pass.

- Replaced the old gradient scooter badge with the supplied green delivery-rider logo everywhere the brand appears: landing, login, register, admin rail and all portal rails.
- Finished the shared motion system (press springs, hover tilt, staggered results, result cross-fades and the sliding sidebar highlight) and applied it consistently to every account role.
- Seeded the two final demo customers, `customer01` and `customer02`, with Gmail plus-addresses that land in the same inbox I can open on demo day.
- Added the final database dump and the editable Word documentation for the submission portal.
- Re-ran the full test suite and the live demo flow: registration, OTP, login, lockout, forgot/change password, monitoring script and dashboard.

**Where I got stuck**

The supplied logo arrived only as an image in the chat, not as a file in the project, so the first build had a broken image path. The final database also still had no customer accounts because the earlier test customers had been deleted during cleanup.

**How I solved it**

I extracted the attached image from the session record, cropped it to the artwork and saved it as `frontend/assets/images/cabago_logo.png` with a matching rounded app-icon treatment. I extended `seed.py` with the two final customer accounts, ran it against the live database, and verified the accounts, password hashes and email-verification state. Then I regenerated the SQL dump and the Word documentation from the final state.

**What I learned about security**

"Done" is not the same as "submittable". A feature can pass every test and still fail the submission because the evidence is missing: a dump with no records, a journal with no final week, or a demo account nobody can open. The last week was mostly about making the evidence match the system.

**Commits this week:** 2

---

## Totals

| Week | Dates | Commits |
|---|---|---|
| 1 | 1-7 Nov 2026 | 4 |
| 2 | 8-14 Nov 2026 | 6 |
| 3 | 15-21 Nov 2026 | 5 |
| 4 | 22-28 Nov 2026 | 5 |
| 5 | 29 Nov-4 Dec 2026 | 2 |
| **Total** | | **22** |
