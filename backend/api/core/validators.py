"""Seeded field validation (handout §4.4 - §4.10).

Every rule here is server-side. The browser mirrors the same rules for
instant feedback, but the server is the one that decides (handout §18:
"Turn JavaScript off and register with bad input. Does the server catch
it? Yes").

Error messages are written out in full because the handout grades the
exact wording (Error Message Mapping, §4.10).
"""
from __future__ import annotations

import re
from datetime import date, datetime

from .exceptions import ApiError
from .seed_values import (
    MAX_NAME_LENGTH,
    MAX_PASSWORD_LENGTH,
    MAX_USERNAME_LENGTH,
    MIN_NAME_LENGTH,
    MIN_PASSWORD_LENGTH,
    MIN_USERNAME_LENGTH,
)

ID_NUMBER_RE = re.compile(r"^\d{4}-\d{4}$")
EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
PH_MOBILE_RE = re.compile(r"^(?:09\d{9}|\+639\d{9})$")
ZIP_RE = re.compile(r"^\d{4}$")
USERNAME_RE = re.compile(r"^[A-Za-z][A-Za-z0-9]*$")
#: Letters, commas and spaces only (allergies).
ALLERGIES_RE = re.compile(r"^[A-Za-z, ]+$")
#: Letters, digits, spaces and hyphens (delivery landmark - "near 7-Eleven").
LANDMARK_RE = re.compile(r"^[A-Za-z0-9 '\-]+$")
#: Title Case, where a word may be a number ("Poblacion 2").
TITLE_CASE_RE = re.compile(r"^[A-Z][A-Za-z0-9]*(?: (?:[A-Z][A-Za-z0-9]*|\d+))*$")
#: Letters and spaces only (City, Province, Country).
WORDS_ONLY_RE = re.compile(r"^[A-Za-z ]+$")
#: Letters, digits and spaces (Barangay - "Poblacion 2" is a real barangay).
WORDS_DIGITS_RE = re.compile(r"^[A-Za-z0-9 ]+$")
#: Anything that is not a letter, a digit or whitespace counts as the
#: "special character" the password policy requires. A space is therefore
#: allowed in a password but never satisfies the special-character rule.
PASSWORD_SPECIAL_RE = re.compile(r"[^A-Za-z0-9\s]")
#: Barangay names carry symbols: "Bay-ang", "St. John", "Don Mariano",
#: "Purok 3-A". Allow the punctuation that occurs in real PH place names.
BARANGAY_RE = re.compile(r"^[A-Za-z0-9 '\-.,&/()]+$")

#: Name extensions offered by the dropdown (handout §4.5).
NAME_EXTENSIONS = ("Jr.", "Sr.", "I", "II", "III", "IV", "IX", "X")

#: Cuisines for this system (handout §4.2 - dropdown, server-checked).
CUISINE_PREFERENCES = (
    "Filipino",
    "Ilocano",
    "Bisaya",
    "Pampanga-style",
    "None",
)

MIN_AGE = 18


def _fail(field: str, message: str) -> None:
    raise ApiError(400, message, errors={field: [message]}, code="VALIDATION")


# ---------------------------------------------------------------------
# ID Number (handout §4.4)
# ---------------------------------------------------------------------
def validate_id_number(value: str | None) -> str:
    text = (value or "").strip()
    if not text:
        _fail("id_number", "ID Number is required.")
    if not ID_NUMBER_RE.match(text):
        _fail("id_number", "ID Number must follow the format xxxx-xxxx.")
    return text


# ---------------------------------------------------------------------
# Names (handout §4.5)
# ---------------------------------------------------------------------
def validate_name_part(value: str | None, field: str, label: str) -> str | None:
    """Apply every §4.5 rule to one name field.

    Letters only, no digits, no special characters, no double spaces, no
    all-caps, no three identical letters in a row, Title Case, and a
    length between 2 and the seeded maximum (24).
    """
    if value is None:
        return None
    text = value.strip()
    if not text:
        return None

    if len(text) > MAX_NAME_LENGTH:
        _fail(field, f"{label} must be at most {MAX_NAME_LENGTH} characters.")
    if len(text) < MIN_NAME_LENGTH:
        _fail(field, f"{label} must be at least {MIN_NAME_LENGTH} characters.")
    if any(ch.isdigit() for ch in text):
        _fail(field, f"Numbers are not allowed in {label}.")
    if not all(ch.isalpha() or ch == " " for ch in text):
        _fail(field, f"Special characters are not allowed in {label}.")
    if "  " in text:
        _fail(field, f"Double space is not allowed in {label}.")
    if text.isupper():
        _fail(field, f"Do not use all capital letters in {label}.")
    if text != text.title():
        _fail(field, f"First letter of your {label.lower()} must be capital.")
    if re.search(r"(.)\1\1", text):
        _fail(field, f"Three consecutive identical letters are not allowed in {label}.")
    return text


def validate_name_extension(value: str | None) -> str | None:
    """``Jr.`` / ``Sr.`` or a typed value such as ``III`` (handout §4.5)."""
    if value is None:
        return None
    text = value.strip()
    if not text:
        return None
    if text in ("Jr.", "Sr."):
        return text
    if text in ("I", "II", "III", "IV", "IX", "X"):
        return text
    _fail("name_extension", "Name Extension must be Jr., Sr., or a valid value.")


# ---------------------------------------------------------------------
# Birthdate / Age (handout §4.6)
# ---------------------------------------------------------------------
def validate_birthdate(value: str | None) -> tuple[date, int]:
    """Parse the birthdate and derive the age on the server."""
    if not value or not str(value).strip():
        _fail("birthdate", "Birthdate is required.")
    try:
        born = datetime.strptime(str(value).strip(), "%Y-%m-%d").date()
    except ValueError:
        _fail("birthdate", "Birthdate must be a valid date.")
    today = date.today()
    if born > today:
        _fail("birthdate", "Birthdate cannot be in the future.")
    age = (
        today.year
        - born.year
        - ((today.month, today.day) < (born.month, born.day))
    )
    if age < MIN_AGE:
        _fail("birthdate", f"You must be at least {MIN_AGE} years old to register.")
    return born, age


# ---------------------------------------------------------------------
# Address (handout §4.7)
# ---------------------------------------------------------------------
def validate_address_part(
    value: str | None,
    field: str,
    label: str,
    *,
    title_case: bool,
    allow_digits: bool = False,
) -> str:
    text = (value or "").strip()
    if not text:
        _fail(field, f"{label} is required.")
    if title_case:
        pattern = WORDS_DIGITS_RE if allow_digits else WORDS_ONLY_RE
        allowed = "letters, digits and spaces" if allow_digits else "letters and spaces"
        if not pattern.match(text):
            _fail(field, f"{label} may contain {allowed} only.")
        if "  " in text:
            _fail(field, f"Double space is not allowed in {label}.")
        if not (2 <= len(text) <= 50):
            _fail(field, f"{label} must be 2 to 50 characters.")
        if not TITLE_CASE_RE.match(text):
            _fail(field, f"{label} must be in Title Case.")
        return text

    # Purok / Street: letters, digits and spaces, 3-50 characters.
    if not all(ch.isalnum() or ch == " " for ch in text):
        _fail(field, f"{label} may contain letters, digits and spaces only.")
    if "  " in text:
        _fail(field, f"Double space is not allowed in {label}.")
    if not (3 <= len(text) <= 50):
        _fail(field, f"{label} must be 3 to 50 characters.")
    return text


def validate_barangay(value: str | None) -> str:
    """Barangay names — letters, digits, spaces and place-name symbols.

    Real Cabadbaran barangays include ``Bay-ang`` (hyphen) and
    ``Poblacion 2`` (digit), so the generic Title-Case rule is too strict
    here. We keep the safety rules (no double spaces, 2-50 chars) but allow
    the punctuation that actually occurs in barangay names.
    """
    text = (value or "").strip()
    if not text:
        _fail("barangay", "Barangay is required.")
    if not BARANGAY_RE.match(text):
        _fail(
            "barangay",
            "Barangay may contain letters, digits, spaces and symbols "
            "(- ' . , & / ( )).",
        )
    if "  " in text:
        _fail("barangay", "Double space is not allowed in Barangay.")
    if not (2 <= len(text) <= 50):
        _fail("barangay", "Barangay must be 2 to 50 characters.")
    return text


def validate_zip(value: str | None) -> str:
    text = (value or "").strip()
    if not text:
        _fail("zip_code", "ZIP Code is required.")
    if not ZIP_RE.match(text):
        _fail("zip_code", "ZIP Code must be exactly 4 digits.")
    return text


# ---------------------------------------------------------------------
# Email / username / password (handout §4.8, §4.9)
# ---------------------------------------------------------------------
def validate_email(value: str | None) -> str:
    text = (value or "").strip().lower()
    if not text:
        _fail("email", "Email is required.")
    if not EMAIL_RE.match(text) or len(text) > 100:
        _fail("email", "Please enter a valid email address.")
    return text


def normalize_phone(phone: str | None) -> str | None:
    """Normalise a Philippine mobile number to ``+63XXXXXXXXX``.

    Kept here (rather than only in the new registration flow) because the
    owner/admin profile screens still post a plain phone number.
    """
    if not phone:
        return None
    value = re.sub(r"[\s\-()]", "", phone.strip())
    if not PH_MOBILE_RE.match(value):
        _fail(
            "phone",
            "Contact number must be 11 digits and start with 09.",
        )
    return "+63" + value[1:] if value.startswith("09") else value


def validate_username(value: str | None) -> str:
    text = (value or "").strip()
    if not text:
        _fail("username", "Username is required.")
    if not (MIN_USERNAME_LENGTH <= len(text) <= MAX_USERNAME_LENGTH):
        _fail(
            "username",
            f"Username must be {MIN_USERNAME_LENGTH} to {MAX_USERNAME_LENGTH} characters.",
        )
    if not USERNAME_RE.match(text):
        _fail("username", "Username may contain letters and digits only, and must start with a letter.")
    return text


def password_policy_errors(password: str | None) -> list[str]:
    """Every unmet password rule, in plain language.

    One policy for registration, password reset and in-app password
    changes. The browser mirrors these same rules for live feedback, but
    this function is what actually decides (handout §18).
    """
    text = password or ""
    errors: list[str] = []

    if len(text) < MIN_PASSWORD_LENGTH:
        errors.append(
            f"Password must be at least {MIN_PASSWORD_LENGTH} characters long."
        )
    if len(text) > MAX_PASSWORD_LENGTH:
        errors.append(
            f"Password must be at most {MAX_PASSWORD_LENGTH} characters."
        )
    if not re.search(r"[A-Z]", text):
        errors.append("Password must include at least one uppercase letter (A-Z).")
    if not re.search(r"[a-z]", text):
        errors.append("Password must include at least one lowercase letter (a-z).")
    if not re.search(r"\d", text):
        errors.append("Password must include at least one number (0-9).")
    if not PASSWORD_SPECIAL_RE.search(text):
        errors.append(
            "Password must include at least one special character "
            "(e.g. ! @ # $ % & *)."
        )
    return errors


def password_strength(password: str | None) -> str:
    """Weak / Medium / Strong, using the same rules as the policy.

    * Weak   - any required character class is missing, or the length is
      outside the allowed range. Cannot be submitted.
    * Medium - meets every rule but is shorter than 10 characters.
    * Strong - meets every rule and is 10+ characters.
    """
    text = password or ""
    if password_policy_errors(text):
        return "Weak"
    if len(text) < 10:
        return "Medium"
    return "Strong"


def validate_password(password: str | None) -> str:
    """Enforce the shared password policy (registration and reset).

    The message lists every unmet rule at once, so the customer can fix
    the whole password in one pass instead of discovering the rules one
    rejection at a time.
    """
    text = password or ""
    if not text:
        _fail("password", "Password is required.")

    errors = password_policy_errors(text)
    if errors:
        _fail("password", " ".join(errors))
    return text


def validate_strong_password(password: str | None) -> str:
    """A password *change* must land on a Strong password.

    Registration accepts any password that meets the shared policy (Medium
    or Strong). A reset is the moment to raise the bar: the new password
    must also be at least 10 characters, which is what the strength meter
    calls "Strong".
    """
    text = validate_password(password)
    if password_strength(text) != "Strong":
        _fail(
            "password",
            "Choose a stronger password: use at least 10 characters.",
        )
    return text


def validate_password_confirmation(password: str | None, confirmation: str | None) -> None:
    if (password or "") != (confirmation or ""):
        _fail("confirm_password", "Passwords do not match.")


# ---------------------------------------------------------------------
# System fields (handout §4.2) + security answers (§5)
# ---------------------------------------------------------------------
def validate_cuisine(value: str | None) -> str | None:
    if value is None or not str(value).strip():
        return None
    text = str(value).strip()
    if text not in CUISINE_PREFERENCES:
        _fail("cuisine_preference", "Please select a valid cuisine preference.")
    return text


def validate_allergies(value: str | None) -> str | None:
    if value is None or not str(value).strip():
        return None
    text = str(value).strip()
    if len(text) > 100:
        _fail("allergies", "Allergies may contain at most 100 characters.")
    if not ALLERGIES_RE.match(text):
        _fail("allergies", "Allergies may contain letters, commas and spaces only.")
    return text


def validate_landmark(value: str | None) -> str | None:
    if value is None or not str(value).strip():
        return None
    text = str(value).strip()
    if len(text) < 3 or len(text) > 100:
        _fail("delivery_landmark", "Delivery Landmark must be 3 to 100 characters.")
    if not LANDMARK_RE.match(text):
        _fail(
            "delivery_landmark",
            "Delivery Landmark may contain letters, digits, spaces and hyphens only.",
        )
    return text


def validate_security_answer(value: str | None, field: str = "answer") -> str:
    """2-50 characters, letters and spaces only, no double spaces (§5)."""
    text = (value or "").strip()
    if not text:
        _fail(field, "Your Answer is required.")
    if not (2 <= len(text) <= 50):
        _fail(field, "Your Answer must be 2 to 50 characters.")
    if not all(ch.isalpha() or ch == " " for ch in text):
        _fail(field, "Your Answer may contain letters and spaces only.")
    if "  " in text:
        _fail(field, "Double space is not allowed in Your Answer.")
    return text


def normalize_answer(value: str) -> str:
    """Lowercase + collapse spaces before hashing (handout §5)."""
    return " ".join(value.strip().lower().split())


def validate_privacy_consent(accepted: bool | None) -> None:
    """Registration is refused unless the box is ticked (handout §4.3)."""
    if not accepted:
        _fail("privacy_consent", "You must agree to the Privacy Notice to register.")


def validate_captcha(answer: str | None, expected: str | None) -> None:
    """Compare a CAPTCHA answer case-insensitively (handout §7.1)."""
    if not answer or not expected:
        _fail("captcha", "Captcha is required.")
    if answer.strip().lower() != expected.strip().lower():
        _fail("captcha", "Captcha answer is incorrect.")
