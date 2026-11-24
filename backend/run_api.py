"""FastAPI entry point - CabaGo API on port 8000.

Usage (from backend/, venv active):

    python run.py
    python run.py --port 8001 --no-reload
"""
from __future__ import annotations

import argparse
import os

import uvicorn


def main() -> None:
    parser = argparse.ArgumentParser(description="Run the CabaGo FastAPI server")
    # Bind dual-stack: :: accepts both IPv6 (::1, which is where
    # "localhost" resolves on many machines) and IPv4-mapped 127.0.0.1.
    parser.add_argument("--host", default=os.getenv("API_HOST", "::"))
    parser.add_argument("--port", type=int, default=int(os.getenv("API_PORT", "8000")))
    parser.add_argument("--no-reload", action="store_true")
    args = parser.parse_args()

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
