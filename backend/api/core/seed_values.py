"""Seeded security parameters (IT 107 handout §2.2).

Every timer, length and threshold in the security layer comes from here so
the numbers can be traced back to the student's number in one place:

    student number 241-00864  ->  D1 = 6 (second-to-last digit)
                                 D2 = 4 (last digit)

Formulas (handout §2.2 "Mine" column):

    min username length      6 + (D1 mod 3)              = 6
    max username length      16 + (D2 mod 5)             = 20
    min password length      8 + (D2 mod 4)              = 8
    max name field length    20 + D2                     = 24
    failures before "Forgot Password?" link   2 + (D1 mod 2)   = 2
    lockout tier 1 (3 fails)      15 + D1                 = 21 s
    lockout tier 2 (6 fails)      30 + (2 x D1)           = 42 s
    lockout tier 3 (9 fails)      60 + (4 x D1)           = 84 s
    OTP expiry (minutes)         3 + (D2 mod 3)           = 4 min
    idle session timeout (min)   5 + (D1 mod 5)          = 6 min
    IP block threshold           8 + D2                   = 12
    auth question A             Q[(D2 mod 8) + 1]         = Q5
    auth question B             Q[((D2 + 3) mod 8) + 1] = Q8
    auth question C             Q[((D2 + 5) mod 8) + 1] = Q2

Change `STUDENT_NUMBER` (or the D1/D2 constants) and every downstream
limit, timer and question follows.
"""
from __future__ import annotations

# --- identity ---------------------------------------------------------
STUDENT_NUMBER = "241-00864"
D1 = 6  # second-to-last digit
D2 = 4  # last digit


def _d1() -> int:
    return D1


def _d2() -> int:
    return D2


# --- lengths (handout §2.2) -------------------------------------------
MIN_USERNAME_LENGTH = 6 + (_d1() % 3)                    # 6
MAX_USERNAME_LENGTH = 16 + (_d2() % 5)                   # 20
MIN_PASSWORD_LENGTH = 8 + (_d2() % 4)                    # 8
MAX_PASSWORD_LENGTH = 64
MAX_NAME_LENGTH = 20 + _d2()                            # 24
MIN_NAME_LENGTH = 2

# --- lockout (handout §8.3) ------------------------------------------
FAILURES_BEFORE_FORGOT_LINK = 2 + (_d1() % 2)             # 2
LOCKOUT_TIER_1_SECONDS = 15 + _d1()                      # 21
LOCKOUT_TIER_2_SECONDS = 30 + (2 * _d1())                # 42
LOCKOUT_TIER_3_SECONDS = 60 + (4 * _d1())                # 84
#: Failures that trigger each tier (3 / 6 / 9 consecutive failures).
LOCKOUT_TIER_FAILURES = (3, 6, 9)
LOCKOUT_TIER_SECONDS = (
    LOCKOUT_TIER_1_SECONDS,
    LOCKOUT_TIER_2_SECONDS,
    LOCKOUT_TIER_3_SECONDS,
)

# --- OTP (handout §6.2) ----------------------------------------------
#: How long a code stays usable.
#:
#: The handout formula (handout §2.2) is 3 + (D2 mod 3) = 4 minutes for
#: student 241-00864, and this build follows the seed exactly.
OTP_EXPIRY_MINUTES_FORMULA = 3 + (_d2() % 3)              # 4 (handout)
OTP_EXPIRY_MINUTES = OTP_EXPIRY_MINUTES_FORMULA           # 4 (matches the seed)
OTP_MAX_ATTEMPTS = 3
#: How long the "Resend code" link stays disabled after a code is sent.
#: Same length as the expiry, so the moment a code dies the customer can
#: already ask for a fresh one.
OTP_RESEND_COOLDOWN_SECONDS = 60
OTP_RESEND_LIMIT = 3
OTP_RESEND_WINDOW_MINUTES = 15
OTP_LENGTH = 6

#: Roles that must prove the emailed log-in OTP (handout §8).
#:
#: The customer and restaurant-owner accounts are self-registered, so the
#: emailed code is what proves the address is real. The admin and rider
#: accounts are provisioned by the system (seeded / created by an admin)
#: rather than registered by their holder, so they sign in with the
#: password + CAPTCHA alone.
OTP_REQUIRED_ROLES = ("customer", "restaurant")

# --- session (handout §8.4) -----------------------------------------
IDLE_TIMEOUT_MINUTES = 5 + (_d1() % 5)                  # 6
IDLE_WARNING_MINUTES = IDLE_TIMEOUT_MINUTES - 1         # 5
ACCESS_TOKEN_MINUTES = 15

# Demo override: for the live demo the idle timeout is shortened to a few
# seconds so "signed out because you were idle" can be shown instantly
# instead of after six minutes. The warning fires half-way through. Set
# either value to None to fall back to the seeded minutes above.
IDLE_TIMEOUT_SECONDS: int | None = 10
IDLE_WARNING_SECONDS: int | None = 5

#: Master switch for the idle auto-logout. Set to False to remove it
#: completely - the client then never warns and never signs anyone out.
IDLE_LOGOUT_ENABLED = False

# --- IP blocking (handout §12, protection 5) ------------------------
IP_BLOCK_THRESHOLD = 8 + _d2()                          # 12
IP_BLOCK_WINDOW_MINUTES = 10
IP_BLOCK_MINUTES = 10

# --- password history (handout §11) --------------------------------
PASSWORD_HISTORY_DEPTH = 3

# --- authentication questions (handout §5, §2.2) --------------------
QUESTION_BANK = {
    1: "What was the name of your first pet?",
    2: "Who was your best friend in elementary school?",
    3: "Who was your favorite teacher in high school?",
    4: "What is your mother's maiden first name?",
    5: "What street did you live on in Grade 1?",
    6: "What was the first song you learned by heart?",
    7: "What was the name of your elementary school?",
    8: "What dish did you cook for the first time?",
}

AUTH_QUESTION_NUMBERS = (
    (_d2() % 8) + 1,             # Q5
    ((_d2() + 3) % 8) + 1,       # Q8
    ((_d2() + 5) % 8) + 1,       # Q2
)

AUTH_QUESTIONS = tuple(QUESTION_BANK[n] for n in AUTH_QUESTION_NUMBERS)


def seed_table() -> list[tuple[str, str, str]]:
    """Rows for the seed table on page 1 of the documentation."""
    return [
        ("Min username length", "6 + (D1 mod 3)", str(MIN_USERNAME_LENGTH)),
        ("Max username length", "16 + (D2 mod 5)", str(MAX_USERNAME_LENGTH)),
        ("Min password length", "8 + (D2 mod 4)", str(MIN_PASSWORD_LENGTH)),
        ("Max length of each name field", "20 + D2", str(MAX_NAME_LENGTH)),
        (
            'Failed log-ins before "Forgot Password?" appears',
            "2 + (D1 mod 2)",
            str(FAILURES_BEFORE_FORGOT_LINK),
        ),
        ("Lockout tier 1 (seconds)", "15 + D1", str(LOCKOUT_TIER_1_SECONDS)),
        (
            "Lockout tier 2 (seconds)",
            "30 + (2 x D1)",
            str(LOCKOUT_TIER_2_SECONDS),
        ),
        (
            "Lockout tier 3 (seconds)",
            "60 + (4 x D1)",
            str(LOCKOUT_TIER_3_SECONDS),
        ),
        (
            "OTP expiry (minutes)",
            "3 + (D2 mod 3)",
            str(OTP_EXPIRY_MINUTES),
        ),
        (
            "Idle session timeout (minutes)",
            "5 + (D1 mod 5)",
            str(IDLE_TIMEOUT_MINUTES),
        ),
        (
            "IP block threshold (failures in 10 min, any account)",
            "8 + D2",
            str(IP_BLOCK_THRESHOLD),
        ),
        ("Auth question A", f"Q[({D2} mod 8) + 1]", f"Q{AUTH_QUESTION_NUMBERS[0]}"),
        (
            "Auth question B",
            f"Q[(({D2} + 3) mod 8) + 1]",
            f"Q{AUTH_QUESTION_NUMBERS[1]}",
        ),
        (
            "Auth question C",
            f"Q[(({D2} + 5) mod 8) + 1]",
            f"Q{AUTH_QUESTION_NUMBERS[2]}",
        ),
    ]
