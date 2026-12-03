# Privacy Note — CabaGo (handout: RA 10173)

**CabaGo — food delivery for Cabadbaran City, Agusan del Norte**
Applies to every person who creates a CabaGo account: customers,
restaurant owners and riders.

This note lists which fields are **personal data** and which are
**sensitive personal information** under the Data Privacy Act of 2012
(RA 10173), and why each one is needed.

---

## 1. What we collect, and why we need it

| Field | Kind | Why we need it |
|---|---|---|
| **ID Number** (xxxx-xxxx) | Personal | It is the account's primary key and stops the same person registering twice (it is issued by your school/employer, and we only store the number, never a scan). |
| **First, Middle, Family Name** | Personal | The rider has to know who to hand the food to, and the restaurant needs a name for the order. |
| **Name Extension** (Jr./Sr./…) | Personal | Keeps two people with the same name apart. |
| **Birthdate and Age** | Personal | Confirms the account holder is 18 or older (the handout's minimum age). The server calculates the age from the birthdate — the browser never sends an age. |
| **Address** — purok/street, barangay, city, province, country, ZIP | Personal | Where the food is delivered, and which of the town's delivery areas it falls in. |
| **Email address** | Personal | Your sign-in name, where the one-time codes and security alerts are sent, and how we reach you about an order. |
| **Contact number** | **Sensitive** | The rider calls it when they are outside. |
| **Username** | Personal | Your sign-in name and the label a restaurant sees on an order. |
| **Password** | **Sensitive** | It proves you are you. We store only a one-way bcrypt hash — never the password itself. |
| **Security-question answers** (×3) | **Sensitive** | They let you prove you are you when you have forgotten your password. Stored as one-way bcrypt hashes, lowercased first. |
| **Cuisine preference** | Personal | A default suggestion, and a filter so we do not show you food you never want. |
| **Allergies / dietary restrictions** | **Sensitive** | We pass it to the kitchen so your food does not contain what you cannot eat. It is free text, limited to letters, commas and spaces. |
| **Delivery landmark** | Personal | Cabadbaran's street addresses are often imprecise; a landmark ("near 7-Eleven") gets the food to you. |
| **Order history** (items, totals, payment method, delivery address) | Personal | Your receipts, your reorder band, and the restaurant's takings. |
| **Payment** | **Sensitive** | CabaGo is **cash on delivery** — no card number is ever stored. We only record that the order was paid in cash and how much the rider collected. |
| **Security logs** (login events, IP address, browser/device, timestamp) | Personal | So we can detect an attack on your account and tell you about it. |
| **Device / consent dates** | Personal | The date you ticked the privacy consent box, and the date your email was verified. |

**What we do not collect:** no card or bank details, no government ID
numbers beyond the ID Number above, no health records, no location
history beyond the delivery address, and no data from third-party
advertising trackers.

---

## 2. How the information is protected

| Protection | How |
|---|---|
| **Passwords, security answers, one-time codes** | Hashed with **bcrypt** — a one-way function. Even an administrator, even a stolen database file, cannot read them. |
| **Contact number** | Encrypted with **AES-256-GCM** before it is stored. The database column shows only a masked hint (`+63•••••1234`); the readable number is decrypted only for you, the assigned rider and the admin who must contact you. |
| **Transport** | The API refuses to start in production without an HTTPS public URL, and sends `Strict-Transport-Security` on every response. |
| **Database access** | Every query is parameterised — user input is never pasted into SQL. |
| **Sessions** | A 15-minute access token and a 6-minute idle timeout, so an abandoned device does not stay signed in. |
| **Access to your data** | Customers see only their own orders; a restaurant sees the orders for its own kitchen; a rider sees only the delivery they claimed. Every attempt to reach someone else's data is refused and logged. |
| **Logs** | The activity log is append-only. Nothing in the application updates or deletes a log row, and every admin view of the monitoring dashboard is itself logged. |
| **Secrets** | Database credentials, the encryption key and the SMTP password live in an environment file that is never committed to Git. |

---

## 3. How long we keep it

| Data | Kept for |
|---|---|
| Your account (profile, addresses, preferences) | As long as your account is open, and for 12 months after you close it (so your orders can still be reconciled with the restaurants). |
| Order history | 24 months — needed for the restaurants' and riders' bookkeeping. |
| Security logs | 24 months. After that they are archived or deleted, so an old entry cannot be used against you later. |
| One-time codes | Deleted once used or once expired (4 minutes). |
| Password history | The last 3 password hashes, so the system can refuse a reused password. Overwritten as you change it. |

---

## 4. Who we share it with — and who we do not

We share the minimum needed to deliver your food:

- **The restaurant** preparing your order sees your name, your order and the delivery address.
- **The rider** assigned to your delivery sees your name, the pickup address, the delivery address and your contact number.
- **Nobody else.** We do not sell your information, and we do not share it with advertisers or data brokers.

We may disclose information if the law requires it (for example, a valid
court order), and we will tell you unless the law forbids us to.

---

## 5. Your rights (as RA 10173 provides)

You have the right to:

- **Know** what we hold about you — ask us for a copy at any time.
- **Correct** anything wrong — you can edit your profile in the app.
- **Be informed** before we share or disclose your information.
- **Object** to processing that is not needed to deliver your food.
- **Have your account and personal data deleted**, except where we must
  keep it (order records needed for tax and bookkeeping).

To exercise any of these, contact us at **privacy@cabago.ph** or visit
the CabaGo admin office in Cabadbaran City, Agusan del Norte.

---

## 6. Consent

By ticking the consent box on the registration form you confirm that
you have read this notice and agree to the collection and processing of
your personal data in accordance with the Data Privacy Act of 2012
(RA 10173). We store the date and time of your consent with your
account, so we can show when you agreed.

You may withdraw consent at any time by closing your account.

---

*In the app: **Profile → Privacy Notice**, or the link on the
registration and sign-in screens.*
