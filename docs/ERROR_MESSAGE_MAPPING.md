# Error Message Mapping — CabaGo

Every validation rule, with the exact message the server sends. The
browser mirrors these rules for instant feedback, but the **server**
decides — the messages below are the ones that appear under the field
they belong to (the API returns them in
`error.errors.<field>`, and the Flutter client shows them there).

---

## 1. ID Number (§4.4)

| Input | Message |
|---|---|
| `1234` | `ID Number must follow the format xxxx-xxxx.` |
| empty | `ID Number is required.` |
| an ID Number that already exists | `This ID Number is already registered.` |

## 2. Name fields (§4.5)

Applies to **First Name**, **Middle Name**, **Family Name**.

| Input | Message |
|---|---|
| `juan` | `First letter of your first name must be capital.` |
| `JUAN` | `Do not use all capital letters in First Name.` |
| `Ju4n` | `Numbers are not allowed in First Name.` |
| `Juan!` | `Special characters are not allowed in First Name.` |
| `Juan  Carlo` | `Double space is not allowed in First Name.` |
| `Juaaan` | `Three consecutive identical letters are not allowed in First Name.` |
| longer than 24 characters | `First Name must be at most 24 characters.` |
| shorter than 2 characters | `First Name must be at least 2 characters.` |

**Name Extension** — must be `Jr.`, `Sr.` or a typed value such as
`I`, `II`, `III`, `IV`, `IX`, `X`:

| Input | Message |
|---|---|
| `Dr` | `Name Extension must be Jr., Sr., or a valid value.` |

## 3. Birthdate and Age (§4.6)

| Input | Message |
|---|---|
| `2015-01-01` (under 18) | `You must be at least 18 years old to register.` |
| a date in the future | `Birthdate cannot be in the future.` |
| empty or unreadable | `Birthdate is required.` / `Birthdate must be a valid date.` |

The **age is never sent by the browser** — the server recalculates it
from the birthdate and stores it.

## 4. Address (§4.7)

**Purok / Street**

| Input | Message |
|---|---|
| `12` (too short) | `Purok / Street must be 3 to 50 characters.` |
| `12 Rizal St!` | `Purok / Street may contain letters, digits and spaces only.` |
| `12  Rizal` | `Double space is not allowed in Purok / Street.` |

**Barangay** (place-name symbols are allowed — `Bay-ang`, `Poblacion 2`)

| Input | Message |
|---|---|
| empty | `Barangay is required.` |
| `Poblacion@2` | `Barangay may contain letters, digits, spaces and symbols.` |
| `Poblacion  2` | `Double space is not allowed in Barangay.` |
| `X` (too short) | `Barangay must be 2 to 50 characters.` |
| `Bay-ang`, `Poblacion 2`, `St. John` | accepted |

**Municipality-City / Province / Country** (letters and spaces, Title Case)

| Input | Message |
|---|---|
| empty | `Municipality / City is required.` |
| `cabadbaran city` | `Municipality / City must be in Title Case.` |
| `Cabadbaran2` | `Municipality / City may contain letters and spaces only.` |
| `Cabadbaran  City` | `Double space is not allowed in Municipality / City.` |
| `X` (too short) | `Municipality / City must be 2 to 50 characters.` |

**ZIP Code**

| Input | Message |
|---|---|
| `86` | `ZIP Code must be exactly 4 digits.` |
| empty | `ZIP Code is required.` |

## 5. Email (§4.8)

| Input | Message |
|---|---|
| `juan@` | `Please enter a valid email address.` |
| empty | `Email is required.` |
| longer than 100 characters | `Please enter a valid email address.` |
| an email already registered | `This email is already registered.` |

Email is stored in lower case.

## 6. Username (§4.9, seeded 6–20)

| Input | Message |
|---|---|
| `abc` (too short) | `Username must be 6 to 20 characters.` |
| `abcdefghijklmnopqrstu` (too long) | `Username must be 6 to 20 characters.` |
| `1abc` (starts with a digit) | `Username may contain letters and digits only, and must start with a letter.` |
| `ab_cd` | `Username may contain letters and digits only, and must start with a letter.` |
| empty | `Username is required.` |
| already taken | `That username is already taken.` |

## 7. Password (§4.9, seeded minimum 8)

| Input | Message |
|---|---|
| empty | `Password is required.` |
| `short1` | `Password must be at least 8 characters long.` |
| `alllettersonly` | `Password must include at least one number (0-9).` |
| `12345678` | `Password must include at least one uppercase letter (A-Z). Password must include at least one lowercase letter (a-z).` (every unmet rule is listed at once) |
| `password1` (no capital, no symbol) | `Password must include at least one uppercase letter (A-Z). Password must include at least one special character (e.g. ! @ # $ % & *).` |
| longer than 64 characters | `Password must be at most 64 characters.` |

**Re-enter Password** — `Passwords do not match.`
**Reuse of an old password** — `You cannot reuse a recent password.`

**Strength meter** (Weak / Medium / Strong):

| Password | Rating |
|---|---|
| any rule above unmet | **Weak** — cannot be submitted |
| every rule met, but under 10 characters | **Medium** |
| every rule met and 10+ characters | **Strong** |

**Forgot password / Change password** — the new password must rate
**Strong**; a Medium one is refused with
`Choose a stronger password: use at least 10 characters.`
Registration accepts Medium or Strong.

## 8. System fields (§4.2)

**Contact Number**

| Input | Message |
|---|---|
| `12345` | `Contact number must be 11 digits and start with 09.` |
| empty (it is required) | `Contact number must be 11 digits and start with 09.` |

**Cuisine Preference** (dropdown — the server re-checks the value)

| Input | Message |
|---|---|
| `Martian` | `Please select a valid cuisine preference.` |

Allowed: Filipino, Ilocano, Bisaya, Pampanga-style, None.

**Allergies / Restrictions**

| Input | Message |
|---|---|
| `peanut!` | `Allergies may contain letters, commas and spaces only.` |
| longer than 100 characters | `Allergies may contain at most 100 characters.` |

**Delivery Landmark**

| Input | Message |
|---|---|
| `ab` (too short) | `Delivery Landmark must be 3 to 100 characters.` |
| `near #7` | `Delivery Landmark may contain letters, digits, spaces and hyphens only.` |

## 9. Authentication questions (§5)

| Input | Message |
|---|---|
| empty | `Your Answer is required.` |
| `a` (too short) | `Your Answer must be 2 to 50 characters.` |
| `Rizal St.1` | `Your Answer may contain letters and spaces only.` |
| `Rizal  Street` | `Double space is not allowed in Your Answer.` |

A wrong answer is answered with the **same** message as a wrong
password: `Invalid username or password.`

## 10. Privacy consent (§4.3)

| Input | Message |
|---|---|
| the box is not ticked | `You must agree to the Privacy Notice to register.` |

## 11. CAPTCHA (§7)

| Input | Message |
|---|---|
| wrong answer | `Captcha answer is incorrect.` |
| empty | `Captcha is required.` |

## 12. Log-in and lockout (§8)

| Situation | Message |
|---|---|
| wrong password / unknown username | `Invalid username or password.` |
| the account is locked | `Account locked. Try again in {n} seconds.` |
| the IP is blocked | `Too many failed attempts from this network. Try again in {n} seconds.` |
| the account is not verified yet | `Verify your email first. Use the verification code we sent you.` |
| the account is deactivated | `This account has been deactivated.` |

The same message is returned whether or not the username exists.

## 13. One-time codes (§6)

| Situation | Message |
|---|---|
| wrong code | `That code is incorrect. {n} attempt(s) left.` |
| no code requested yet | `No active code. Request a new one.` |
| expired | `That code has expired. Request a new one.` |
| three wrong entries | `Too many wrong entries. Request a new code.` |
| empty | `Enter the 6-digit code.` |
| resend too soon | `Please wait {n} seconds before requesting another code.` |

## 14. Forgot / change password (§10, §11)

| Situation | Message |
|---|---|
| the answers do not match | `Your Answer and Re-enter Answer do not match.` |
| the code is not valid | `Request a new reset code.` |
| success | `Successfully Change Password.` |
| the new password is one of the last three | `You cannot reuse a recent password.` |
| the current password is wrong (profile change) | `Your current password is incorrect.` |

## 15. Account already verified / already taken

| Situation | Message |
|---|---|
| the email is registered | `This email is already registered.` |
| the username is taken | `That username is already taken.` |
| the ID Number is registered | `This ID Number is already registered.` |
| the email is in use by another account | `That email is already in use.` |

## 16. Honeypot (protection 8)

| Input | Message |
|---|---|
| the hidden field is filled | `Registration could not be processed.` |

Deliberately uninformative — a bot learns nothing from it.

---

## Where the rules live

| Layer | File |
|---|---|
| The rules and these messages | `backend/api/core/validators.py` |
| Seeded lengths and limits | `backend/api/core/seed_values.py` |
| The same rules for the browser | `frontend/lib/core/utils/validators.dart` |
| The tests that prove them | `backend/tests/test_it107_security.py`, `backend/tests/test_auth.py` |
