"""Creates the target database if it does not exist.

Usage:  .venv/Scripts/python scripts/ensure_db.py [db_name]
Defaults to the db name in DATABASE_URL (cabago_v2).

Connects to the `postgres` maintenance database using the SAME
credentials as DATABASE_URL, so the role also needs CREATEDB (the
managed `cabago_app` role has it).
"""
import sys
import os
import psycopg2
from dotenv import load_dotenv

load_dotenv(os.path.join(os.path.dirname(__file__), "..", ".env"))

url = os.getenv(
    "DATABASE_URL", "postgresql://postgres:postgres@localhost:5432/cabago_v2")

# postgresql://user:password@host:port/dbname
between = url.split("://", 1)[1]
creds, rest = between.split("@", 1)
user, password = creds.split(":", 1)
hostport, _, _ = rest.partition("/")
host, _, port = hostport.partition(":")
dbname = sys.argv[1] if len(sys.argv) > 1 else url.rsplit("/", 1)[-1]

conn = psycopg2.connect(host=host or "localhost", port=int(port or 5432),
                        dbname="postgres", user=user, password=password,
                        connect_timeout=3)
conn.autocommit = True
cur = conn.cursor()
cur.execute("SELECT 1 FROM pg_database WHERE datname=%s", (dbname,))
if cur.fetchone():
    print(f"{dbname}: exists")
else:
    cur.execute(f'CREATE DATABASE "{dbname}"')
    print(f"{dbname}: created")
conn.close()
