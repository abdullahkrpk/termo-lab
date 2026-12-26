"""Dalga 3B regresyon testleri (guvenlik P0/P1 + kopru/rapor/arac)."""

from __future__ import annotations

import json
import os
import re
import sqlite3
import subprocess
import sys
from pathlib import Path

import pytest

from backend import db as db_module
from conftest import ONBOARDING, PASSWORD, TERMS, unique_email

ROOT = Path(__file__).resolve().parents[2]
DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."


def _register(client, email=None, password=PASSWORD, marketing=False):
    email = email or unique_email()
    response = client.post("/api/v2/auth/register", json={
        "email": email, "password": password,
        "terms_accepted": True, "terms_version": TERMS,
        "email_marketing_opt_in": marketing,
    })
    assert response.status_code == 201, response.text
    return response, email


def _verify(client, email, code):
    return client.post("/api/v2/auth/verify-email", json={"email": email, "code": code})


def _db():
    return sqlite3.connect(str(db_module.db_path()))


# --------------------------- ENV fail-closed -------------------------------
def _run_security_import(env_overrides: dict[str, str | None]) -> subprocess.CompletedProcess:
    env = dict(os.environ)
    env["ENV"] = "production"
    env.pop("IK_TOKEN_SECRET", None)
    for key, value in env_overrides.items():
        if value is None:
            env.pop(key, None)
        else:
            env[key] = value
    return subprocess.run(
        [sys.executable, "-c", "import backend.security as s; print(len(s.TOKEN_SECRET))"],
        cwd=str(ROOT), env=env, capture_output=True, text=True, timeout=120,
    )


def test_production_without_secret_fails_closed():
    result = _run_security_import({})
    assert result.returncode != 0
    assert "RuntimeError" in result.stderr and "IK_TOKEN_SECRET" in result.stderr


@pytest.mark.parametrize("secret", ["dev-only-change-me", "kisa-anahtar"])
def test_production_rejects_weak_or_placeholder_secret(secret):
    result = _run_security_import({"IK_TOKEN_SECRET": secret})
    assert result.returncode != 0
    assert "RuntimeError" in result.stderr


def test_production_accepts_strong_secret():
    result = _run_security_import({"IK_TOKEN_SECRET": "x" * 48})
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == "48"


def test_dev_secret_is_random_not_placeholder(app_module):
    assert app_module.security.TOKEN_SECRET != b"dev-only-change-me"
    assert len(app_module.security.TOKEN_SECRET) == 32
    assert app_module.security.ALLOW_DEV_OTP is True


# --------------------------- reset token tek kullanim -----------------------
def test_reset_token_is_single_use(client):
    response, email = _register(client)
    _verify(client, email, response.json()["dev_otp"])
    forgot = client.post("/api/v2/auth/forgot-password", json={"email": email})
    code = forgot.json()["dev_otp"]
    verify = client.post("/api/v2/auth/forgot-password/verify-code",
                         json={"email": email, "code": code})
    token = verify.json()["reset_token"]
    first = client.post("/api/v2/auth/reset-password",
                        json={"reset_token": token, "new_password": "YeniSifre456"})
    assert first.status_code == 200, first.text
    second = client.post("/api/v2/auth/reset-password",
                         json={"reset_token": token, "new_password": "BaskaSifre789"})
    assert second.status_code == 422
    assert second.json()["error"]["code"] == "OTP_INVALID"
    login = client.post("/api/v2/auth/login", json={"email": email, "password": "BaskaSifre789"})
    assert login.status_code == 401


def test_forged_reset_token_rejected(client):
    response, email = _register(client)
    _verify(client, email, response.json()["dev_otp"])
    forged = "eyJ1aWQiOiJ4Iiwib3RwIjoieSIsInAiOiJyZXNldCIsImV4cCI6NDEwMjQ0NDgwMH0." + "0" * 64
    result = client.post("/api/v2/auth/reset-password",
                         json={"reset_token": forged, "new_password": "YeniSifre456"})
    assert result.status_code == 422
    assert result.json()["error"]["code"] == "INVALID_RESET_TOKEN"
    # Kullanici sifresi degismedi.
    assert client.post("/api/v2/auth/login",
                       json={"email": email, "password": PASSWORD}).status_code == 200


# --------------------------- Google OAuth ----------------------------------
class _FakeResponse:
    def __init__(self, status_code: int, payload: dict):
        self.status_code = status_code
        self._payload = payload

    def json(self) -> dict:
        return self._payload


class _FakeGoogleClient:
    claims: dict = {}

    def __init__(self, *args, **kwargs):
        pass

    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False

    def post(self, *args, **kwargs):
        return _FakeResponse(200, {"access_token": "fake-token"})

    def get(self, *args, **kwargs):
        return _FakeResponse(200, dict(_FakeGoogleClient.claims))


def _google_login(client, app_module, monkeypatch, claims, sub):
    _FakeGoogleClient.claims = claims
    monkeypatch.setattr(app_module.httpx, "Client", _FakeGoogleClient)
    monkeypatch.setenv("GOOGLE_CLIENT_ID", "test-client")
    monkeypatch.setenv("GOOGLE_CLIENT_SECRET", "test-secret")
    state = "state-" + sub
    cookie = app_module.security.sign_payload({"state": state, "verifier": "v"}, 600)
    client.cookies.set("ik_oauth", cookie)
    return client.get("/api/v2/auth/google/callback",
                      params={"code": "auth-code", "state": state},
                      follow_redirects=False)


def test_google_unverified_email_is_forbidden(client, app_module, monkeypatch):
    email = unique_email("google-unverified")
    result = _google_login(client, app_module, monkeypatch,
                           {"email": email, "sub": "sub-unverified",
                            "email_verified": False}, "u1")
    assert result.status_code == 403
    assert result.json()["error"]["code"] == "GOOGLE_EMAIL_UNVERIFIED"
    with _db() as conn:
        assert conn.execute("SELECT COUNT(*) FROM users WHERE email = ?", (email,)).fetchone()[0] == 0


def test_google_links_existing_verified_account(client, app_module, monkeypatch):
    response, email = _register(client)
    _verify(client, email, response.json()["dev_otp"])
    client.cookies.clear()
    result = _google_login(client, app_module, monkeypatch,
                           {"email": email, "sub": "sub-verified",
                            "email_verified": True}, "v1")
    assert result.status_code in (302, 307), result.text
    assert result.headers["location"].startswith("/?next=")
    with _db() as conn:
        row = conn.execute(
            "SELECT u.id FROM oauth_accounts o JOIN users u ON u.id = o.user_id "
            "WHERE o.provider = 'google' AND o.provider_user_id = 'sub-verified'").fetchone()
    assert row is not None
    assert client.get("/api/v2/auth/me").status_code == 200


def test_google_pre_hijack_protection_clears_unverified_password(client, app_module, monkeypatch):
    response, email = _register(client)
    client.cookies.clear()
    with _db() as conn:
        user_id = conn.execute("SELECT id FROM users WHERE email = ?", (email,)).fetchone()[0]
    result = _google_login(client, app_module, monkeypatch,
                           {"email": email, "sub": "sub-hijack",
                            "email_verified": True}, "h1")
    assert result.status_code in (302, 307), result.text
    with _db() as conn:
        password_hash, verified = conn.execute(
            "SELECT password_hash, email_verified FROM users WHERE id = ?", (user_id,)).fetchone()
        pending = conn.execute(
            "SELECT COUNT(*) FROM otp_codes WHERE user_id = ? AND used_at IS NULL "
            "AND invalidated_at IS NULL", (user_id,)).fetchone()[0]
    assert password_hash is None
    assert verified == 1
    assert pending == 0


# --------------------------- enumeration ----------------------------------
def test_register_existing_verified_is_neutral(client):
    response, email = _register(client)
    _verify(client, email, response.json()["dev_otp"])
    client.cookies.clear()
    with _db() as conn:
        before = conn.execute(
            "SELECT COUNT(*) FROM otp_codes WHERE user_id = "
            "(SELECT id FROM users WHERE email = ?)", (email,)).fetchone()[0]
    again = client.post("/api/v2/auth/register", json={
        "email": email, "password": PASSWORD, "terms_accepted": True,
        "terms_version": TERMS,
    })
    assert again.status_code == 201, again.text
    body = again.json()
    assert body == {
        "next_step": "verify_email",
        "email": email,
        "resend_cooldown_seconds": 60,
        "expires_in_seconds": 600,
    }
    with _db() as conn:
        users = conn.execute("SELECT COUNT(*) FROM users WHERE email = ?", (email,)).fetchone()[0]
        after = conn.execute(
            "SELECT COUNT(*) FROM otp_codes WHERE user_id = "
            "(SELECT id FROM users WHERE email = ?)", (email,)).fetchone()[0]
    assert users == 1 and after == before


def test_forgot_password_cooldown_is_neutral(client):
    response, email = _register(client)
    _verify(client, email, response.json()["dev_otp"])
    first = client.post("/api/v2/auth/forgot-password", json={"email": email})
    assert first.status_code == 200
    second = client.post("/api/v2/auth/forgot-password", json={"email": email})
    unknown = client.post("/api/v2/auth/forgot-password", json={"email": unique_email("yok")})
    assert second.status_code == 200 and unknown.status_code == 200
    assert second.json() == unknown.json()
    assert "dev_otp" not in second.json()


def test_resend_unknown_email_gets_same_cooldown(client):
    email = unique_email("yok-resend")
    first = client.post("/api/v2/auth/resend-code",
                        json={"email": email, "purpose": "register_verify"})
    assert first.status_code == 200
    assert "dev_otp" not in first.json()
    second = client.post("/api/v2/auth/resend-code",
                         json={"email": email, "purpose": "register_verify"})
    assert second.status_code == 429
    assert second.json()["error"]["code"] == "OTP_RESEND_COOLDOWN"


def test_otp_limiter_returns_429_with_retry_after(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    wrong = "000000" if otp != "000000" else "111111"
    last = None
    for _ in range(21):
        last = client.post("/api/v2/auth/verify-email", json={"email": email, "code": wrong})
    assert last is not None and last.status_code == 429
    assert last.json()["error"]["code"] == "RATE_LIMITED"
    assert int(last.headers["Retry-After"]) > 0


def test_rate_limiter_prunes_old_keys(app_module):
    limiter = app_module.security.RateLimiter(limit=2, window_seconds=0)
    for index in range(2000):
        limiter.hit(f"anahtar-{index}")
    assert len(limiter._events) <= app_module.security.RateLimiter.MAX_KEYS


# --------------------------- guest / onboarding ---------------------------
def test_calc_tool_requires_onboarding(client, user_factory):
    user_factory()
    response = client.post("/api/v2/calc/tool",
                           json={"tool": "radiator", "payload": {"heat_loss_W": 1850.0}})
    assert response.status_code == 403
    assert response.json()["error"]["code"] == "ONBOARDING_REQUIRED"


def test_u_value_tool_and_all_eight_tools(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    payloads = {
        "radiator": {"heat_loss_W": 1850.0},
        "pipe": {"load_kW": 12.0, "delta_T_c": 20.0, "pipe_material": "steel"},
        "boiler": {"total_heat_loss_kcal_h": 10000.0},
        "ufh": {"area_m2": 100.0, "spacing_cm": 15.0},
        "heat-pump": {"building_loss_kW": 12.0},
        "pressure-pump": {"inner_diameter_m": 0.02, "length_m": 30.0,
                          "sum_zeta": 5.0, "heat_load_W": 12000.0,
                          "critical_head_mSS": 3.0},
        "natural-gas": {"inner_diameter_mm": 26.0, "equivalent_length_m": 25.0,
                        "power_kW": 12.0},
        "u-value": {"layers": [
            {"thickness_m": 0.02, "lambda_kcal_mhC": 0.75},
            {"thickness_m": 0.19, "lambda_kcal_mhC": 0.39},
        ]},
    }
    for tool, payload in payloads.items():
        response = client.post("/api/v2/calc/tool", json={"tool": tool, "payload": payload})
        assert response.status_code == 200, (tool, response.text)
        assert response.json()["disclaimer"] == DISCLAIMER
    u_body = client.post("/api/v2/calc/tool",
                         json={"tool": "u-value", "payload": payloads["u-value"]}).json()
    assert u_body["result"]["U_W_m2K"] > 0


def test_require_room_rejects_foreign_room(client, user_factory):
    from test_projects import _project

    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    room = client.post(f"/api/v2/projects/{project['id']}/rooms",
                       json={"name": "Salon"}).json()
    user_factory(onboarding=ONBOARDING)
    own = _project(client, name="Baska Proje")
    foreign = client.delete(
        f"/api/v2/projects/{own['id']}/rooms/{room['id']}")
    assert foreign.status_code == 404
    add = client.post(f"/api/v2/projects/{own['id']}/rooms/{room['id']}/elements",
                      json={"symbol": "DD", "gross_area_m2": 4.0, "k_kcal_m2h_c": 0.5})
    assert add.status_code == 404


# --------------------------- sembol / rapor / snapshot / rehber ------------
def test_element_symbols_match_schema(client, user_factory):
    from test_projects import _project

    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    room = client.post(f"/api/v2/projects/{project['id']}/rooms",
                       json={"name": "Salon"}).json()
    for symbol in ["Dö", "ÇP", "ÇCP", "İK"]:
        response = client.post(
            f"/api/v2/projects/{project['id']}/rooms/{room['id']}/elements",
            json={"symbol": symbol, "gross_area_m2": 4.0, "k_kcal_m2h_c": 0.5})
        assert response.status_code == 201, (symbol, response.text)
    for old_symbol in ["Dİ", "İP", "İCP"]:
        response = client.post(
            f"/api/v2/projects/{project['id']}/rooms/{room['id']}/elements",
            json={"symbol": old_symbol, "gross_area_m2": 4.0, "k_kcal_m2h_c": 0.5})
        assert response.status_code == 422


def test_report_room_qh_is_non_zero(client, user_factory):
    from test_projects import _project, _room_with_window

    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    _room_with_window(client, project["id"])
    assert client.post(f"/api/v2/projects/{project['id']}/calculate").status_code == 200
    with _db() as conn:
        result_json = conn.execute(
            "SELECT result_json FROM calculation_snapshots WHERE project_id = ? "
            "ORDER BY calculated_at DESC LIMIT 1", (project["id"],)).fetchone()[0]
    room_qh = json.loads(result_json)["rooms"][0]["Qh_W"]
    assert room_qh > 0
    report = client.get(f"/api/v2/projects/{project['id']}/report")
    assert f"<td>{room_qh:.0f}</td>" in report.text


def test_project_detail_has_latest_snapshot(client, user_factory):
    from test_projects import _project, _room_with_window

    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    before = client.get(f"/api/v2/projects/{project['id']}").json()
    assert before["latest_snapshot"] is None
    _room_with_window(client, project["id"])
    assert client.post(f"/api/v2/projects/{project['id']}/calculate").status_code == 200
    after = client.get(f"/api/v2/projects/{project['id']}").json()
    snapshot = after["latest_snapshot"]
    assert snapshot is not None
    assert snapshot["id"] and re.fullmatch(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z", snapshot["calculated_at"])
    assert snapshot["total_heat_load_w"] > 0
    assert snapshot["disclaimer"] == DISCLAIMER


def test_guide_content_comes_from_json(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    body = client.get("/api/v2/guide/content").json()
    source = json.loads((ROOT / "frontend" / "guide_content.json").read_text(encoding="utf-8"))
    assert body["guide_sections"] == source["guide_sections"]
    assert body["disclaimer"] == source["disclaimer"]


# --------------------------- headers / 256KB / admin ----------------------
def test_security_headers_and_no_store(client):
    response = client.get("/api/v2/reference/materials")
    assert response.headers["X-Content-Type-Options"] == "nosniff"
    csp = response.headers["Content-Security-Policy"]
    assert "script-src 'self'" in csp
    assert "'unsafe-inline'" not in csp.split("script-src")[1].split(";")[0]
    assert response.headers["Cache-Control"] == "no-store"
    page = client.get("/")
    assert page.headers["X-Frame-Options"] == "DENY"


def test_chunked_body_over_256kb_is_rejected(client):
    def chunks():
        for _ in range(5):
            yield b"A" * (64 * 1024)

    response = client.post("/api/v2/auth/login", content=chunks())
    assert response.status_code == 413
    assert response.json()["error"]["code"] == "PAYLOAD_TOO_LARGE"


def test_admin_email_rejects_crlf_and_sanitizes_html(client, admin_client, app_module, monkeypatch):
    admin_http, _ = admin_client
    response, email = _register(client, marketing=True)
    _verify(client, email, response.json()["dev_otp"])
    user_id = client.get("/api/v2/auth/me").json()["id"]

    bad = admin_http.post("/api/v2/admin/emails/send", json={
        "target_type": "user", "target_value": user_id,
        "subject": "Konu\r\nBcc: kotu@ornek.com",
        "body_html": "<p>Merhaba</p>"})
    assert bad.status_code == 422
    assert bad.json()["error"]["code"] == "INVALID_HEADER"

    captured: list[dict] = []

    class _Result:
        status = "dev_preview"

    def fake_send(conn, template, recipient, **kwargs):
        captured.append({"template": template, "recipient": recipient, **kwargs})
        return _Result()

    monkeypatch.setattr(app_module.mailer, "send", fake_send)
    body = ('<p onclick="steal()">Merhaba</p><script>alert(1)</script>'
            '<iframe src="x"></iframe><a href="javascript:alert(2)">tik</a>')
    ok = admin_http.post("/api/v2/admin/emails/send", json={
        "target_type": "user", "target_value": user_id,
        "subject": "Duyuru", "body_html": body})
    assert ok.status_code == 200, ok.text
    sent_html = captured[-1]["body_html"]
    assert "<script" not in sent_html and "<iframe" not in sent_html
    assert "onclick" not in sent_html and "javascript:" not in sent_html
    assert "Merhaba" in sent_html


def test_429_responses_include_retry_after_header(client):
    _, email = _register(client)
    cooldown = client.post("/api/v2/auth/resend-code", json={
        "email": email, "purpose": "register_verify",
    })
    assert cooldown.status_code == 429
    assert "retry-after" in {k.lower() for k in cooldown.headers}
    retry_val = int(cooldown.headers["Retry-After"])
    assert 1 <= retry_val <= 60
    assert retry_val == cooldown.json()["error"]["details"]["retry_after_seconds"]

    login_email = unique_email("limit429")
    last = None
    for _ in range(9):
        last = client.post("/api/v2/auth/login", json={
            "email": login_email, "password": PASSWORD,
        })
    assert last is not None and last.status_code == 429
    assert int(last.headers["Retry-After"]) > 0


def test_db_path_supports_ik_db_path_fallback(monkeypatch, tmp_path):
    alt = tmp_path / "alt.db"
    monkeypatch.delenv("ISI_DB_PATH", raising=False)
    monkeypatch.setenv("IK_DB_PATH", str(alt))
    assert db_module.db_path() == alt

