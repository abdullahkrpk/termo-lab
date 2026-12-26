"""Linux-only offline smoke test: python test_bundle.py /path/to/bundle.zip"""
import os
import secrets
import sqlite3
import subprocess
import sys
from contextlib import closing
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.parse import parse_qs, urlsplit
from zipfile import ZipFile

import httpx


def smoke(bundle):
    with TemporaryDirectory(dir="/tmp") as tmp:
        root = Path(tmp) / "isi-api"
        with ZipFile(bundle) as archive:
            assert not any(name.endswith((".env", ".db", ".sqlite", ".apk", ".html"))
                           for name in archive.namelist())
            archive.extractall(root)
        db = Path(tmp) / "isi-private" / "isi.db"
        os.environ.update(HOME=tmp, ISI_DB_PATH=str(db), ENV="production", IK_DEV_OTP="0",
                          IK_API_HOST="api.example.com", IK_TOKEN_SECRET=secrets.token_urlsafe(48),
                          SMTP_HOST="smtp.invalid", SMTP_USER="test", SMTP_FROM="test@example.invalid",
                          SMTP_PASSWORD=secrets.token_urlsafe(), GOOGLE_CLIENT_ID="test.invalid",
                          GOOGLE_CLIENT_SECRET=secrets.token_urlsafe())
        init = [sys.executable, "-BS", "init_empty.py"]
        subprocess.run(init, cwd=root, check=True)
        duplicate = subprocess.run(init, cwd=root, capture_output=True)
        assert duplicate.returncode and b"FileExistsError" in duplicate.stderr
        with closing(sqlite3.connect(db)) as conn:
            assert conn.execute("SELECT count(*) FROM users").fetchone() == (0,)
            assert conn.execute("SELECT count(*) FROM projects").fetchone() == (0,)
        print("PASS: fresh private empty database, no overwrite")
        sys.path.insert(0, str(root))
        from passenger_wsgi import application
        from backend import rust_bridge, security
        assert security.IS_PRODUCTION and not security.ALLOW_DEV_OTP
        transport = httpx.WSGITransport(app=application)
        with httpx.Client(transport=transport, base_url="https://api.example.com") as client:
            for path, status in [
                ("/api/v2/auth/me", 401), ("/api/v2/projects", 401),
                ("/", 404), ("/openapi.json", 404), ("/guide_content.json", 404),
                ("https://other.example.com/api/v2/projects", 400),
                ("http://api.example.com/api/v2/projects", 403),
            ]:
                result = client.get(path)
                assert result.status_code == status, (path, result.status_code)
            assert client.post("/api/v2/auth/login", json={}).status_code == 422
            oauth = client.get("/api/v2/auth/google/start")
            assert oauth.is_redirect and "secure" in oauth.headers["set-cookie"].lower()
            url = urlsplit(oauth.headers["location"])
            assert url.hostname == "accounts.google.com"
            assert parse_qs(url.query)["redirect_uri"] == ["https://api.example.com/api/v2/auth/google/callback"]
        print("PASS: WSGI authorization, routing, HTTPS, host, POST, OAuth redirect only")
        ref = rust_bridge.reference()
        assert len(ref["settlements"]) == 548 and len(ref["materials"]) == 190
        assert {s["name"] for s in ref["settlements"] if s["is_flagged"]} == {
            "Kahta", "Bozcaada", "Kuşadası", "Yunak"}
        boiler = rust_bridge.run_tool("boiler", {
            "total_heat_loss_kcal_h": 15000.0, "safety_factor": 0.1, "dhw_load_kW": 4.0})
        assert boiler["recommended_standard_kW"] == 24 and boiler["disclaimer"]
        print("PASS: Rust 548 locations, 190 materials, 4 flagged, boiler 24 kW")


if __name__ == "__main__":
    smoke(sys.argv[1])
