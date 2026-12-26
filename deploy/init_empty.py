"""First installation only. Takes a new, private data directory as argument."""

import os
import sqlite3
import sys
from contextlib import closing
from pathlib import Path


def initialize(directory):
    root = Path(__file__).resolve().parent
    dest = Path(directory).expanduser().resolve()
    if dest.is_relative_to(root) or "public_html" in dest.parts or "public_html" in root.parts:
        raise SystemExit("Keep the application and data outside public_html and apart.")
    schema = (root / "db" / "schema_v2.sql").read_text(encoding="utf-8")
    os.umask(0o077)
    dest.mkdir(mode=0o700, exist_ok=False)
    path = dest / "isi.db"
    with closing(sqlite3.connect(path)) as conn:
        if conn.execute("PRAGMA journal_mode=WAL").fetchone()[0].lower() != "wal":
            raise SystemExit("SQLite WAL unavailable")
        conn.executescript(schema)
        if conn.execute("PRAGMA user_version").fetchone()[0] != 3:
            raise SystemExit("Unexpected schema version")
        if conn.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
            raise SystemExit("Database integrity check failed")
    print(f"ISI_DB_PATH={path}")


if __name__ == "__main__":
    if len(sys.argv) > 2:
        raise SystemExit("Usage: python init_empty.py [/home/ACCOUNT/isi-private]")
    initialize(sys.argv[1] if len(sys.argv) == 2 else Path.home() / "isi-private")
