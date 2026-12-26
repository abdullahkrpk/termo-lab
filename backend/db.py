"""V2 SQLite baglantisi, v3 sema kurulumu ve v2->v3 migrasyonu.

- WAL + foreign_keys her baglantida acilir.
- Yeni kullaniciya HICBIR proje tohumlanmaz.
- user_version=2 ise once .bak yedegi alinir, sonra migrasyon kosar.
"""

from __future__ import annotations

import os
import shutil
import sqlite3
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]  # v2/
SCHEMA_PATH = ROOT / "db" / "schema_v2.sql"
MIGRATION_PATH = ROOT / "db" / "migrate_v2_to_v3.sql"
DEFAULT_DB_PATH = ROOT / "db" / "isi_kaybi_v2.db"


def db_path() -> Path:
    return Path(os.environ.get("ISI_DB_PATH") or os.environ.get("IK_DB_PATH") or str(DEFAULT_DB_PATH))


def utcnow() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def connect(path: str | Path | None = None) -> sqlite3.Connection:
    target = Path(path) if path is not None else db_path()
    target.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(target), check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode = WAL")
    conn.execute("PRAGMA foreign_keys = ON")
    conn.execute("PRAGMA busy_timeout = 5000")
    return conn


def _user_version(conn: sqlite3.Connection) -> int:
    return int(conn.execute("PRAGMA user_version").fetchone()[0])


def init_db(path: str | Path | None = None) -> None:
    target = Path(path) if path is not None else db_path()
    target.parent.mkdir(parents=True, exist_ok=True)
    existing = target.exists() and target.stat().st_size > 0

    if existing:
        conn = connect(target)
        try:
            version = _user_version(conn)
        finally:
            conn.close()
        if version == 2:
            backup = target.with_suffix(target.suffix + ".bak")
            shutil.copy2(target, backup)
            conn = connect(target)
            try:
                conn.executescript(MIGRATION_PATH.read_text(encoding="utf-8"))
                conn.commit()
            finally:
                conn.close()

    schema = SCHEMA_PATH.read_text(encoding="utf-8")
    conn = connect(target)
    try:
        conn.executescript(schema)
        conn.commit()
    finally:
        conn.close()
