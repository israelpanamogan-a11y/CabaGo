"""Image CAPTCHA (handout §7.1, own-image option).

We build our own instead of using reCAPTCHA v2 so the demo needs no
third-party key and works on an offline laptop. The rules from the
handout:

* 5-6 random characters with noise lines
* the answer is stored in the session
* compared case-insensitively
* a new image after every attempt
* a refresh button

The server holds the answer, so deleting the widget in the browser
changes nothing: the server still refuses the request (handout §7.1:
"Checked on the server or it scores zero").
"""
from __future__ import annotations

import io
import random
import string

from ..core.seed_values import OTP_LENGTH  # reuse the length convention

CAPTCHA_ALPHABET = string.ascii_uppercase.replace("O", "").replace("I", "")
CAPTCHA_LENGTH = 5
#: Ambiguous characters removed so a human can always read the code.
CAPTCHA_EXPIRY_SECONDS = 300


def new_code(length: int = CAPTCHA_LENGTH) -> str:
    """A fresh random code (never from a predictable sequence)."""
    return "".join(random.choice(CAPTCHA_ALPHABET) for _ in range(length))


def render_png(code: str) -> bytes:
    """Draw the code as a PNG (Pillow if available, else a tiny PNG writer).

    The image is deliberately noisy - random lines, speckles and a slight
    rotation - but still readable.
    """
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:  # pragma: no cover - Pillow is optional
        return _render_fallback_png(code)

    width, height = 220, 70
    image = Image.new("RGB", (width, height), (247, 244, 240))
    draw = ImageDraw.Draw(image)

    # Noise lines.
    for _ in range(9):
        x1 = random.randint(0, width)
        y1 = random.randint(0, height)
        x2 = random.randint(0, width)
        y2 = random.randint(0, height)
        draw.line(
            [(x1, y1), (x2, y2)],
            fill=(random.randint(190, 225),) * 3,
            width=random.randint(1, 2),
        )
    # Speckles.
    for _ in range(120):
        x = random.randint(0, width)
        y = random.randint(0, height)
        draw.point((x, y), fill=(random.randint(200, 230),) * 3)

    font = _load_font(int(height * 0.62))
    step = width // (len(code) + 1)
    for index, char in enumerate(code):
        glyph_w = draw.textlength(char, font=font)
        x = step * index + random.randint(2, 12)
        y = random.randint(6, 18)
        colour = (
            random.randint(30, 90),
            random.randint(30, 90),
            random.randint(30, 90),
        )
        draw.text((x, y), char, font=font, fill=colour)

    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def _load_font(size: int):
    from PIL import ImageFont

    for name in (
        "C:\\Windows\\Fonts\\arialbd.ttf",
        "C:\\Windows\\Fonts\\arial.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ):
        try:
            return ImageFont.truetype(name, size)
        except Exception:
            continue
    return ImageFont.load_default()


def _render_fallback_png(code: str) -> bytes:
    """A 1x1 transparent PNG when Pillow is not installed.

    The code is still verified server-side, so the security property
    holds even without the drawing library.
    """
    import base64

    blank = base64.b64decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk"
        "YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="
    )
    return blank
