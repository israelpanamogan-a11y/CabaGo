"""AES-256 encryption at rest for sensitive fields (handout §12, protection 13).

The handout asks for one sensitive system field to be encrypted with
AES-256 and decrypted only for the person who owns it. We use AES-256-GCM
(``cryptography``'s AESGCM): authenticated encryption, so a tampered
ciphertext fails to decrypt instead of returning garbage.

Two keys, both secrets:

* ``FIELD_ENCRYPTION_KEY`` - 32 bytes, base64. The AES key.
* ``FIELD_INDEX_KEY``      - any length, base64. The HMAC key used for the
  *blind index*: a deterministic, non-reversible fingerprint that still
  lets us answer "is this the same phone number?" without decrypting
  every row.

Why two keys? A blind index must be deterministic (same input -> same
output) while the encryption itself must be non-deterministic (random
nonce per row). Reusing one key for both would leak equality between
rows, so they are kept apart.

Design Decisions note (handout §12, "Your call"):
``Encryption can be reversed with the key - right for data you must show
again, like a PhilHealth number. Hashing is not encryption - right for
passwords, answers and OTPs, which you only ever compare.`` We follow
exactly that split: passwords / answers / OTPs are bcrypt hashes, the
contact number is AES-256 ciphertext.
"""
from __future__ import annotations

import base64
import hashlib
import hmac
import os
import secrets

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

#: 12-byte nonce (GCM standard) prefixed to the ciphertext.
NONCE_BYTES = 12


def _key_from_env(name: str, length: int | None = None) -> bytes:
    """Read a base64 key from the environment, or derive a dev default.

    In production the env var must be set (the config guard refuses to
    boot without it). In development we derive a stable key from the JWT
    secret so the app still runs out of the box.
    """
    raw = os.getenv(name)
    if raw:
        try:
            return base64.urlsafe_b64decode(raw.encode("utf-8"))
        except Exception as exc:  # pragma: no cover - configuration error
            raise ValueError(f"{name} is not valid base64") from exc

    from .config import get_settings

    fallback = get_settings().jwt_secret_key or "cabago-dev-field-key"
    material = f"{name}:{fallback}".encode("utf-8")
    if length:
        return hashlib.sha256(material).digest()[:length]
    return hashlib.sha256(material).digest()


def _aes_key() -> bytes:
    raw = os.getenv("FIELD_ENCRYPTION_KEY")
    if raw:
        try:
            key = base64.urlsafe_b64decode(raw.encode("utf-8"))
        except Exception as exc:  # pragma: no cover - configuration error
            raise ValueError("FIELD_ENCRYPTION_KEY is not valid base64") from exc
        if len(key) != 32:
            raise ValueError("FIELD_ENCRYPTION_KEY must decode to 32 bytes")
        return key

    from .config import get_settings

    fallback = get_settings().jwt_secret_key or "cabago-dev-field-key"
    return hashlib.sha256(f"aes256:{fallback}".encode("utf-8")).digest()


def encrypt_field(plaintext: str | None) -> str | None:
    """Encrypt one value with AES-256-GCM.

    Returns ``base64(nonce || ciphertext||tag)``. ``None`` in, ``None`` out
    so optional fields stay optional.
    """
    if plaintext is None or plaintext == "":
        return None
    key = _aes_key()
    nonce = secrets.token_bytes(NONCE_BYTES)
    blob = AESGCM(key).encrypt(nonce, plaintext.encode("utf-8"), None)
    return base64.urlsafe_b64encode(nonce + blob).decode("ascii")


def decrypt_field(ciphertext: str | None) -> str | None:
    """Decrypt a value produced by :func:`encrypt_field`.

    Returns ``None`` for empty input. Raises ``ValueError`` when the
    ciphertext has been tampered with (wrong key or modified bytes).
    """
    if not ciphertext:
        return None
    key = _aes_key()
    try:
        raw = base64.urlsafe_b64decode(ciphertext.encode("ascii"))
    except Exception as exc:
        raise ValueError("Ciphertext is not valid base64") from exc
    nonce, blob = raw[:NONCE_BYTES], raw[NONCE_BYTES:]
    try:
        return AESGCM(key).decrypt(nonce, blob, None).decode("utf-8")
    except InvalidTag as exc:
        raise ValueError("Ciphertext failed authentication") from exc


def blind_index(plaintext: str | None) -> str | None:
    """Deterministic, non-reversible fingerprint of a value.

    Lets the app answer "same contact number?" without storing the number
    in the clear. Same input -> same output (that is the point), but the
    output cannot be turned back into the input.
    """
    if not plaintext:
        return None
    key = _key_from_env("FIELD_INDEX_KEY")
    normalized = plaintext.strip().lower().encode("utf-8")
    return hmac.new(key, normalized, hashlib.sha256).hexdigest()


def mask_phone(phone: str | None) -> str | None:
    """A non-reversible display hint, e.g. ``+63•••••1234``.

    Stored in the plain ``users.phone`` column so nobody can read the
    real number straight out of the database.
    """
    if not phone:
        return None
    digits = "".join(ch for ch in phone if ch.isdigit())
    if len(digits) < 4:
        return "••••"
    return f"+63•••••{digits[-4:]}"
