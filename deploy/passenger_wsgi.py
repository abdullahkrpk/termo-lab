"""Private Passenger entry point for the mobile API. Never place in public_html."""

import os
import re
import sqlite3
import sys
from contextlib import closing
from pathlib import Path

from a2wsgi import ASGIMiddleware
from fastapi.routing import APIRoute
from starlette.middleware.trustedhost import TrustedHostMiddleware

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))


def required(name):
    value = os.environ.get(name, "")
    if not value.strip():
        raise RuntimeError(f"Missing cPanel environment variable: {name}")
    return value


def initialize():
    if required("ENV") != "production" or os.getenv("IK_DEV_OTP", "0") != "0":
        raise RuntimeError("Only production with IK_DEV_OTP=0 is allowed")
    host = required("IK_API_HOST").lower()
    if not re.fullmatch(r"(?:[a-z0-9][a-z0-9-]*\.)+[a-z]{2,63}", host):
        raise RuntimeError("IK_API_HOST must be a hostname without a scheme or path")
    for name in ("IK_TOKEN_SECRET", "SMTP_HOST", "SMTP_USER", "SMTP_PASSWORD",
                 "SMTP_FROM", "GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET"):
        required(name)
    if os.getenv("SMTP_TLS", "1") != "1" or os.getenv("SMTP_PORT", "587") != "587":
        raise RuntimeError("This package requires SMTP STARTTLS on port 587")
    os.environ["GOOGLE_REDIRECT_URI"] = f"https://{host}/api/v2/auth/google/callback"
    os.environ["ISI_ENGINE_LIB"] = str(ROOT / "libisi_kaybi_engine.so")

    db = Path(required("ISI_DB_PATH"))
    if not db.is_absolute() or db.is_symlink():
        raise RuntimeError("ISI_DB_PATH must be an absolute private file path")
    db = db.resolve()
    if db.is_relative_to(ROOT) or "public_html" in db.parts or "public_html" in ROOT.parts:
        raise RuntimeError("Application and persistent data must stay outside public_html and apart")
    if not db.parent.is_dir() or db.parent.stat().st_mode & 0o077:
        raise RuntimeError("Create a dedicated private data directory with mode 0700")
    os.environ["ISI_DB_PATH"] = str(db)

    from backend import app, rust_bridge

    # WSGI does not send ASGI lifespan events. Initialise a new database only
    # via the separate operator command; never run migrations on worker startup.
    with closing(sqlite3.connect(db.as_uri() + "?mode=rw", uri=True)) as conn:
        if conn.execute("PRAGMA user_version").fetchone()[0] != 3:
            raise RuntimeError("Database must use schema v3")
        if conn.execute("PRAGMA journal_mode").fetchone()[0].lower() != "wal":
            raise RuntimeError("SQLite WAL is required")
        conn.execute("SELECT id FROM users LIMIT 0")
    rust_bridge.get_bridge()
    # Exclude the website mount and schema route. Preserve FastAPI's error
    # handlers and security middleware on all API requests.
    app.router.routes[:] = [
        route for route in app.routes
        if isinstance(route, APIRoute) and route.path.startswith("/api/v2/")
    ]
    app.add_middleware(TrustedHostMiddleware, allowed_hosts=[host], www_redirect=False)
    return ASGIMiddleware(app)


gateway = initialize()


def application(environ, start_response):
    if environ.get("wsgi.url_scheme") != "https":
        start_response("403 Forbidden", [("Cache-Control", "no-store")])
        return [b"HTTPS required"]
    return gateway(environ, start_response)
