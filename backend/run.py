"""CabaGo FastAPI entry point - runs on port 8000.

Usage (from backend/, venv active):

    python run.py
    python run.py --port 8001 --no-reload
"""
from run_api import main

if __name__ == "__main__":
    main()
