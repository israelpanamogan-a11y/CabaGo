"""FastAPI entry point - CabaGo API on port 8000.

Usage (from backend/, venv active):

    python run.py
    python run.py --port 8001 --no-reload
"""
from __future__ import annotations

import argparse
import os
import socket

import uvicorn


def _port_in_use(host: str, port: int) -> bool:
    """True when the port is already accepting connections.

    Starting a second backend otherwise dies with the cryptic
    ``WinError 10013``; a clear message is far more useful.
    """
    targets = ["::1", "127.0.0.1"] if host in ("0.0.0.0", "::") else [host]
    for target in targets:
        family = socket.AF_INET6 if ":" in target else socket.AF_INET
        try:
            with socket.socket(family, socket.SOCK_STREAM) as probe:
                probe.settimeout(0.4)
                if probe.connect_ex((target, port)) == 0:
                    return True
        except OSError:
            continue
    return False


def main() -> None:
    parser = argparse.ArgumentParser(description="Run the CabaGo FastAPI server")
    # Bind dual-stack: :: accepts both IPv6 (::1, which is where
    # "localhost" resolves on many machines) and IPv4-mapped 127.0.0.1.
    parser.add_argument("--host", default=os.getenv("API_HOST", "::"))
    parser.add_argument("--port", type=int, default=int(os.getenv("API_PORT", "8000")))
    parser.add_argument("--no-reload", action="store_true")
    args = parser.parse_args()

    if _port_in_use(args.host, args.port):
        print(
            f"\nPort {args.port} is already in use - a CabaGo backend is "
            f"already running there.\n\n"
            f"  Check it:  http://localhost:{args.port}/api/v1/health\n\n"
            f"  Use that one, or stop it first (PowerShell):\n"
            f"    taskkill /F /T /PID (Get-NetTCPConnection -LocalPort {args.port} -State Listen).OwningProcess\n"
            f"  then run this command again.\n"
        )
        raise SystemExit(1)

    uvicorn.run(
        "api.main:create_app",
        factory=True,
        host=args.host,
        port=args.port,
        reload=not args.no_reload,
        log_level="info",
    )


if __name__ == "__main__":
    main()
