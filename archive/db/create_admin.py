"""
Create or promote an administrator account for CabaGo.

Usage (run from the project root):

    python db/create_admin.py
        -> interactive prompts

    python db/create_admin.py admin@cabago.test s3cretName "Kitchen Overlord"
        -> creates a NEW admin account with that email/password

    python db/create_admin.py --promote someone@example.com
        -> upgrades an EXISTING user to admin 

Reads DATABASE_URL from .env (same as the app).
"""

import os
import sys
from pathlib import Path
from urllib.parse import urlparse, unquote

import pg8000.dbapi
from dotenv import load_dotenv
from werkzeug.security import generate_password_hash

load_dotenv(Path(__file__).resolve().parent.parent / "backend" / ".env")

DATABASE_URL = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:postgres@localhost:5432/cabago",
)

def connect():
    db = urlparse(DATABASE_URL)
    return pg8000.dbapi.connect(
        user=unquote(db.username or ""),
        password=unquote(db.password or ""),
        host=db.hostname or "localhost",
        port=db.port or 5432,
        database=db.path.lstrip("/") or None,
    )

def fetch_user(cur, email):
    cur.execute("SELECT id, full_name, role FROM users WHERE email = %s", (email,))
    row = cur.fetchone()
    if row is None:
        return None
    return {"id": row[0], "full_name": row[1], "role": row[2]}

def create_admin(conn, email, password, full_name):
    cur = conn.cursor()
    cur.execute(
        """
        INSERT INTO users (full_name, email, password_hash, role)
        VALUES (%s, %s, %s, 'admin')
        RETURNING id
        """,
        (full_name, email.lower(), generate_password_hash(password)),
    )
    user_id = cur.fetchone()[0]
    cur.close()
    conn.commit()
    return user_id

def promote(conn, email):
    conn.autocommit = False
    cur = conn.cursor()
    cur.execute("UPDATE users SET role = 'admin' WHERE email = %s", (email.lower(),))
    promoted = cur.rowcount
    cur.close()
    conn.commit()
    return promoted

def main():
    args = sys.argv[1:]

    if args and args[0] == "--promote":
        if len(args) != 2:
            sys.exit("Usage: python db/create_admin.py --promote <email>")
        email = args[1]
        with connect() as conn:
            promoted = promote(conn, email)
        if promoted:
            print(f"Done. {email} is now an admin.")
        else:
            print("No user found with that email — nothing changed.")
        return

    if args:
        if len(args) < 2:
            sys.exit("Usage: python db/create_admin.py <email> <password> [full_name]")
        email, password = args[0], args[1]
        full_name = args[2] if len(args) > 2 else email.split("@")[0].title()
    else:
        email = input("Admin email: ").strip()
        password = input("Admin password: ").strip()
        full_name = input("Full name: ").strip() or email.split("@")[0].title()

    if not email or not password:
        sys.exit("Email and password are both required.")
    if len(password) < 8:
        sys.exit("Password must be at least 8 characters.")

    with connect() as conn:
        cur = conn.cursor()
        existing = fetch_user(cur, email.lower())
        if existing:
            print(f"User '{email}' already exists (role: {existing['role']}).")
            try:
                answer = input("Promote them to admin instead? [y/N] ").strip().lower()
            except EOFError:
                print("(Non-interactive run — answering no. Re-run and pick y to promote.)")
                return
            if answer == "y":
                promote(conn, email)
                print("Done. Role is now admin.")
            return
        cur.close()
        user_id = create_admin(conn, email, password, full_name)
        print(f"Admin created. id={user_id}, email={email}, name={full_name}")

if __name__ == "__main__":
    main()
