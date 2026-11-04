"""Nightly database backup via pg_dump, with rotation (P6).

Usage (from backend/, venv active):
    python scripts/backup.py                # one dump into backend/backups/
    python scripts/backup.py --keep 14      # keep the newest 14 dumps
    python scripts/backup.py --out D:\\\\cabago-backups

The dump uses pg_dump's custom format (-Fc): compressed, and restorable
with pg_restore into a *different* database (see the restore rehearsal
notes in the root README).

Scheduling:
    Windows (Task Scheduler, daily 02:00):
        schtasks /Create /TN "CabaGo nightly backup" /SC DAILY /ST 02:00 ^
          /TR "C:\\path\\to\\venv\\Scripts\\python.exe C:\\path\\to\\backend\\scripts\\backup.py"
    Linux/macOS (cron, daily 02:00):
        0 2 * * * cd /path/to/backend && ./venv/bin/python scripts/backup.py
"""
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from datetime import datetime
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))


def find_pg_dump() -> str:
    """PATH first, then the usual Windows install locations."""
    found = shutil.which("pg_dump")
    if found:
        return found
    import glob as globmod

    for pattern in (
        r"C:\Program Files\PostgreSQL\*\bin\pg_dump.exe",
        r"C:\Program Files (x86)\PostgreSQL\*\bin\pg_dump.exe",
    ):
        matches = sorted(globmod.glob(pattern))
        if matches:
            return matches[-1]
    raise SystemExit(
        "pg_dump not found. Install PostgreSQL or add its bin/ to PATH."
    )


def database_target() -> tuple[dict[str, str], str]:
    """Split DATABASE_URL into pg_dump connection parts + db name."""
    from api.core.config import get_settings

    url = get_settings().database_url
    # "postgresql+psycopg2://..." -> "postgresql://..."
    if "://" in url and "+" in url.split("://", 1)[0]:
        scheme, rest = url.split("://", 1)
        url = scheme.split("+", 1)[0] + "://" + rest
    # Minimal parse: postgresql://user:pass@host:port/dbname
    scheme, rest = url.split("://", 1)
    creds, host_and_db = rest.rsplit("@", 1)
    hostport, _, dbname = host_and_db.partition("/")
    host, _, port = hostport.partition(":")
    user, _, password = creds.partition(":")
    parts = {
        "host": host or "localhost",
        "port": port or "5432",
        "user": user or "postgres",
        "password": password,
        "dbname": dbname.split("?")[0],
    }
    return parts, parts["dbname"]


def main() -> int:
    parser = argparse.ArgumentParser(description="CabaGo nightly pg_dump backup")
    parser.add_argument("--keep", type=int, default=7, help="dumps to retain (default 7)")
    parser.add_argument(
        "--out", type=Path, default=BACKEND_DIR / "backups", help="output directory"
    )
    args = parser.parse_args()

    pg_dump = find_pg_dump()
    parts, dbname = database_target()
    args.out.mkdir(parents=True, exist_ok=True)

    stamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    target = args.out / f"cabago_{stamp}.dump"

    env = dict(os.environ)
    if parts["password"]:
        env["PGPASSWORD"] = parts["password"]
    cmd = [
        pg_dump,
        "-Fc",
        "-h", parts["host"],
        "-p", parts["port"],
        "-U", parts["user"],
        "-f", str(target),
        parts["dbname"],
    ]
    print(f"[backup] {dbname} -> {target}")
    result = subprocess.run(cmd, env=env, capture_output=True, text=True)
    if result.returncode != 0:
        target.unlink(missing_ok=True)
        print(result.stderr.strip(), file=sys.stderr)
        return result.returncode

    # Rotation: keep the newest --keep dumps.
    dumps = sorted(args.out.glob("cabago_*.dump"))
    for stale in dumps[: max(0, len(dumps) - args.keep)]:
        stale.unlink()
        print(f"[backup] pruned {stale.name}")

    size_kb = target.stat().st_size / 1024
    print(f"[backup] OK ({size_kb:,.0f} KB); restore with pg_restore -d <db> {target.name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
