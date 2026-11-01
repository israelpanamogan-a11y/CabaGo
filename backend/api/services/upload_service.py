"""Image upload storage (local disk, swappable for object storage later)."""
from __future__ import annotations

import uuid
from datetime import datetime, timezone
from pathlib import Path

from fastapi import UploadFile

from ..core.config import get_settings
from ..core.exceptions import ApiError

ALLOWED_EXTENSIONS = {"png", "jpg", "jpeg", "webp", "gif"}
ALLOWED_FOLDERS = {"restaurants", "menu_items", "misc"}


async def save_upload(file: UploadFile | None, folder: str) -> dict:
    if folder not in ALLOWED_FOLDERS:
        raise ApiError(
            400, "Unknown upload folder.", errors={"folder": ["unknown"]}
        )
    if file is None or not file.filename:
        raise ApiError(400, "Attach an image under 'file'.")

    settings = get_settings()
    extension = Path(file.filename).suffix.lower().lstrip(".")
    if extension not in ALLOWED_EXTENSIONS:
        raise ApiError(
            400,
            f"Images only: {', '.join(sorted(ALLOWED_EXTENSIONS))}",
            errors={"file": ["unsupported image type"]},
        )

    content = await file.read()
    if len(content) > settings.upload_max_bytes:
        raise ApiError(
            400,
            f"Image is too large (max {settings.upload_max_bytes // (1024 * 1024)} MB).",
            errors={"file": ["too large"]},
        )
    if not content:
        raise ApiError(400, "The uploaded file is empty.")

    name = f"{uuid.uuid4().hex}.{extension}"
    target_dir = Path(settings.upload_folder) / folder
    target_dir.mkdir(parents=True, exist_ok=True)
    (target_dir / name).write_bytes(content)

    base = settings.public_base_url.rstrip("/")
    return {
        "file_url": f"{base}/uploads/{folder}/{name}",
        "relative_path": f"uploads/{folder}/{name}",
        "uploaded_at": datetime.now(timezone.utc)
        .replace(tzinfo=None)
        .isoformat(timespec="seconds")
        + "Z",
    }
