from __future__ import annotations

import os
import sys
import uuid
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]  # v2/
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

TERMS = "v1.0-2026-12"
PASSWORD = "TestPassword123!"

# Test modulleri fixture'lardan once `from backend import ...` yapar; fail-closed
# ENV kurali nedeniyle ortam burada, import'tan once development'a cekilir.
os.environ["ENV"] = "development"
os.environ["ACTIVE_TERMS_VERSION"] = TERMS


@pytest.fixture(scope="session")
def app_module(tmp_path_factory):
    db_file = tmp_path_factory.mktemp("data") / "test_v2.db"
    os.environ["ISI_DB_PATH"] = str(db_file)
    os.environ["ENV"] = "development"
    os.environ["ACTIVE_TERMS_VERSION"] = TERMS
    import importlib

    return importlib.import_module("backend.app")


@pytest.fixture(autouse=True)
def _reset_limiters(app_module):
    app_module.security.login_limiter.clear()
    app_module.security.register_limiter.clear()
    app_module.security.otp_limiter.clear()
    yield


@pytest.fixture()
def client(app_module):
    from fastapi.testclient import TestClient

    with TestClient(app_module.app) as test_client:
        yield test_client


def unique_email(prefix: str = "kullanici") -> str:
    return f"{prefix}-{uuid.uuid4().hex[:12]}@ornek.com"


@pytest.fixture()
def user_factory(client):
    def make(password: str = PASSWORD, email: str | None = None,
             marketing: bool = False, onboarding: dict | None = None):
        email = email or unique_email()
        response = client.post("/api/v2/auth/register", json={
            "email": email, "password": password,
            "terms_accepted": True, "terms_version": TERMS,
            "email_marketing_opt_in": marketing,
        })
        assert response.status_code == 201, response.text
        otp = response.json()["dev_otp"]
        verified = client.post("/api/v2/auth/verify-email",
                               json={"email": email, "code": otp})
        assert verified.status_code == 200, verified.text
        if onboarding:
            saved = client.put("/api/v2/profile", json=onboarding)
            assert saved.status_code == 200, saved.text
        return {"email": email, "password": password,
                "user": verified.json()["user"]}

    return make


ONBOARDING = {
    "full_name": "Ayşe Yılmaz",
    "usage_type": "Ticari",
    "profession_group": "Makina Mühendisi",
}


@pytest.fixture()
def auth_client(client, user_factory):
    user = user_factory(onboarding=ONBOARDING)
    return client, user


@pytest.fixture()
def admin_client(app_module):
    """Ayri bir TestClient ile admin oturumu (kullanicinin cerezini bozmaz)."""
    import sqlite3
    from fastapi.testclient import TestClient
    from backend import db as db_module

    email = unique_email("admin")
    with TestClient(app_module.app) as admin_http:
        response = admin_http.post("/api/v2/auth/register", json={
            "email": email, "password": PASSWORD,
            "terms_accepted": True, "terms_version": TERMS,
        })
        assert response.status_code == 201, response.text
        otp = response.json()["dev_otp"]
        verified = admin_http.post("/api/v2/auth/verify-email",
                                   json={"email": email, "code": otp})
        assert verified.status_code == 200, verified.text
        with sqlite3.connect(str(db_module.db_path())) as conn:
            conn.execute("UPDATE users SET role='admin' WHERE email = ?", (email,))
            conn.commit()
        admin_http.put("/api/v2/profile", json=ONBOARDING)
        yield admin_http, {"email": email, "password": PASSWORD}
