"""Authentication questions and password history (handout §5, §11).

Authentication questions
    The three questions come from the seed (Q5, Q8, Q2 for student
    241-00864). Answers are stored hashed like passwords - lowercased
    first, so "Bantay" and "bantay" both match (handout §5).

Password history
    The last three password hashes are kept so none of them can be
    reused (handout §11).
"""
from __future__ import annotations

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.exceptions import ApiError
from ..core.seed_values import AUTH_QUESTION_NUMBERS, AUTH_QUESTIONS, PASSWORD_HISTORY_DEPTH
from ..core.security import hash_password, verify_password
from ..db.models import PasswordHistory, SecurityAnswer, User


def questions_for_seed() -> list[tuple[int, str]]:
    """``[(number, text), ...]`` for the three seeded questions."""
    return list(zip(AUTH_QUESTION_NUMBERS, AUTH_QUESTIONS))


def save_answers(db: Session, user_id: int, answers: list[str]) -> None:
    """Store the three answers (already validated) hashed."""
    if len(answers) != 3:
        raise ApiError(400, "All three security questions must be answered.")
    for number, answer in zip(AUTH_QUESTION_NUMBERS, answers):
        db.add(
            SecurityAnswer(
                user_id=user_id,
                question_number=number,
                answer_hash=hash_password(answer.lower().strip()),
            )
        )
    db.commit()


def get_answers(db: Session, user_id: int) -> list[SecurityAnswer]:
    return list(
        db.scalars(
            select(SecurityAnswer)
            .where(SecurityAnswer.user_id == user_id)
            .order_by(SecurityAnswer.question_number)
        ).all()
    )


def check_answer(db: Session, user_id: int, question_number: int, answer: str) -> bool:
    """Compare one answer against the stored hash."""
    row = db.scalar(
        select(SecurityAnswer).where(
            SecurityAnswer.user_id == user_id,
            SecurityAnswer.question_number == question_number,
        )
    )
    if row is None:
        return False
    return verify_password(answer.lower().strip(), row.answer_hash)


def question_prompt(db: Session, user_id: int, question_number: int) -> str | None:
    """The text of one of the user's registered questions (never another's)."""
    row = db.scalar(
        select(SecurityAnswer).where(
            SecurityAnswer.user_id == user_id,
            SecurityAnswer.question_number == question_number,
        )
    )
    if row is None:
        return None
    from ..core.seed_values import QUESTION_BANK

    return QUESTION_BANK.get(row.question_number)


# ---------------------------------------------------------------------
# Password history (handout §11)
# ---------------------------------------------------------------------
def record_password(db: Session, user_id: int, password_hash: str) -> None:
    """Remember a password hash and drop the oldest beyond the depth."""
    db.add(PasswordHistory(user_id=user_id, password_hash=password_hash))
    db.flush()
    rows = list(
        db.scalars(
            select(PasswordHistory)
            .where(PasswordHistory.user_id == user_id)
            .order_by(PasswordHistory.created_at.desc(), PasswordHistory.id.desc())
        ).all()
    )
    for stale in rows[PASSWORD_HISTORY_DEPTH:]:
        db.delete(stale)
    db.commit()


def password_reused(db: Session, user_id: int, new_password: str) -> bool:
    """True when the new password matches one of the last three."""
    rows = db.scalars(
        select(PasswordHistory).where(PasswordHistory.user_id == user_id)
    ).all()
    return any(verify_password(new_password, row.password_hash) for row in rows)


def set_password(db: Session, user: User, new_password: str) -> None:
    """Replace the password and remember the old one in the history."""
    old_hash = user.password_hash
    new_hash = hash_password(new_password)
    user.password_hash = new_hash
    db.flush()
    record_password(db, user.id, new_hash)
    if old_hash:
        db.add(PasswordHistory(user_id=user.id, password_hash=old_hash))
        db.commit()
