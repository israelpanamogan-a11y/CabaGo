"""Prints the table names of the configured DATABASE_URL database."""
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
hostport, _, dbname = rest.partition("/")
host, _, port = hostport.partition(":")

conn = psycopg2.connect(host=host or "localhost", port=int(port or 5432),
                        dbname=dbname or "postgres",
                        user=user, password=password, connect_timeout=3)
cur = conn.cursor()
cur.execute("""
    SELECT table_name FROM information_schema.tables
    WHERE table_schema='public' ORDER BY table_name
""")
rows = [r[0] for r in cur.fetchall()]
print("\n".join(rows) if rows else "(no tables)")
conn.close()
