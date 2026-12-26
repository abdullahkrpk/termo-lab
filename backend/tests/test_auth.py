from __future__ import annotations

from conftest import PASSWORD, TERMS, unique_email


def _register(client, email=None, marketing=False, terms=True, version=TERMS):
    email = email or unique_email()
    response = client.post("/api/v2/auth/register", json={
        "email": email, "password": PASSWORD,
        "terms_accepted": terms, "terms_version": version,
        "email_marketing_opt_in": marketing,
    })
    return response, email


def test_register_requires_terms(client):
    response, _ = _register(client, terms=False)
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "TERMS_NOT_ACCEPTED"


def test_register_rejects_wrong_terms_version(client):
    response, _ = _register(client, version="2026.1")
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "TERMS_VERSION_OUTDATED"


def test_register_rejects_extra_fields(client):
    response = client.post("/api/v2/auth/register", json={
        "email": unique_email(), "password": PASSWORD, "terms_accepted": True,
        "terms_version": TERMS, "company": "ACME",
    })
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "VALIDATION_ERROR"


def test_register_returns_next_step_and_dev_otp(client):
    response, email = _register(client)
    assert response.status_code == 201
    body = response.json()
    assert body["next_step"] == "verify_email"
    assert body["email"] == email
    assert len(body["dev_otp"]) == 6
    assert body["expires_in_seconds"] == 600


def test_register_stores_hashes_and_consent(client, app_module):
    import sqlite3
    from backend import db as db_module

    response, email = _register(client, marketing=False)
    otp = response.json()["dev_otp"]
    with sqlite3.connect(str(db_module.db_path())) as conn:
        row = conn.execute(
            "SELECT password_hash, terms_version, terms_accepted_at, email_marketing_opt_in "
            "FROM users WHERE email = ?", (email,)).fetchone()
        otp_hash = conn.execute(
            "SELECT o.code_hash FROM otp_codes o JOIN users u ON u.id = o.user_id "
            "WHERE u.email = ? AND o.purpose='register_verify'", (email,)).fetchone()[0]
    assert row[0].startswith("$argon2id$")
    assert PASSWORD not in row[0]
    assert row[1] == TERMS
    assert row[2]
    assert row[3] == 0  # KVKK: varsayilan pazarlama izni kapali
    assert len(otp_hash) == 64 and otp_hash != otp


def test_verify_email_opens_session(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    verified = client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    assert verified.status_code == 200
    body = verified.json()
    assert body["verified"] is True
    assert body["next_step"] == "onboarding"
    assert body["user"]["email_verified"] is True
    assert client.get("/api/v2/auth/me").status_code == 200


def test_verify_email_wrong_code(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    wrong = "000000" if otp != "000000" else "111111"
    bad = client.post("/api/v2/auth/verify-email", json={"email": email, "code": wrong})
    assert bad.status_code == 422
    assert bad.json()["error"]["code"] == "OTP_INVALID"


def test_otp_max_attempts_invalidates(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    wrong = "000000" if otp != "000000" else "111111"
    for _ in range(5):
        client.post("/api/v2/auth/verify-email", json={"email": email, "code": wrong})
    final = client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    assert final.status_code == 422
    assert final.json()["error"]["code"] == "OTP_MAX_ATTEMPTS"


def test_resend_cooldown(client):
    response, email = _register(client)
    again = client.post("/api/v2/auth/resend-code",
                        json={"email": email, "purpose": "register_verify"})
    assert again.status_code == 429
    assert again.json()["error"]["code"] == "OTP_RESEND_COOLDOWN"
    assert again.json()["error"]["details"]["retry_after_seconds"] > 0


def test_login_unverified_redirects_without_lockout(client):
    response, email = _register(client)
    client.cookies.clear()
    login = client.post("/api/v2/auth/login", json={"email": email, "password": PASSWORD})
    assert login.status_code == 200
    assert login.json()["next_step"] == "verify_email"
    assert "ik_session" not in login.cookies


def test_login_verified_requires_login_otp(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    client.cookies.clear()
    login = client.post("/api/v2/auth/login", json={"email": email, "password": PASSWORD})
    assert login.status_code == 200
    body = login.json()
    assert body["next_step"] == "login_otp"
    assert body["challenge_token"]
    assert body["dev_otp"]
    # Henuz oturum cookie'si verilmemeli.
    assert client.get("/api/v2/auth/me").status_code == 401


def test_login_verify_otp_opens_session(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    client.cookies.clear()
    login = client.post("/api/v2/auth/login", json={"email": email, "password": PASSWORD}).json()
    verified = client.post("/api/v2/auth/login/verify-otp", json={
        "challenge_token": login["challenge_token"], "code": login["dev_otp"]})
    assert verified.status_code == 200, verified.text
    assert verified.json()["authenticated"] is True
    assert client.get("/api/v2/auth/me").status_code == 200


def test_login_wrong_password_is_enumeration_safe(client):
    response, email = _register(client)
    unknown = client.post("/api/v2/auth/login",
                          json={"email": unique_email("yok"), "password": PASSWORD})
    wrong = client.post("/api/v2/auth/login", json={"email": email, "password": "YanlisSifre1"})
    assert unknown.status_code == 401 and wrong.status_code == 401
    assert unknown.json() == wrong.json()
    assert unknown.json()["error"]["message"] == "E-posta veya şifre hatalı."


def test_forgot_password_neutral_and_reset_flow(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    unknown = client.post("/api/v2/auth/forgot-password",
                          json={"email": unique_email("yok")})
    assert unknown.status_code == 200
    assert "dev_otp" not in unknown.json()
    forgot = client.post("/api/v2/auth/forgot-password", json={"email": email})
    assert forgot.status_code == 200
    code = forgot.json()["dev_otp"]
    verify = client.post("/api/v2/auth/forgot-password/verify-code",
                         json={"email": email, "code": code})
    assert verify.status_code == 200
    reset_token = verify.json()["reset_token"]
    reset = client.post("/api/v2/auth/reset-password",
                        json={"reset_token": reset_token, "new_password": "YeniSifre456"})
    assert reset.status_code == 200
    assert reset.json()["sessions_revoked"] is True
    assert client.get("/api/v2/auth/me").status_code == 401
    old = client.post("/api/v2/auth/login", json={"email": email, "password": PASSWORD})
    assert old.status_code == 401
    new = client.post("/api/v2/auth/login", json={"email": email, "password": "YeniSifre456"})
    assert new.status_code == 200 and new.json()["next_step"] == "login_otp"


def test_forgot_verify_rejects_bad_code(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    forgot = client.post("/api/v2/auth/forgot-password", json={"email": email}).json()
    wrong = client.post("/api/v2/auth/forgot-password/verify-code",
                        json={"email": email,
                              "code": "000000" if forgot["dev_otp"] != "000000" else "111111"})
    assert wrong.status_code == 422
    assert wrong.json()["error"]["code"] == "OTP_INVALID"


def test_logout_and_logout_all(client):
    response, email = _register(client)
    otp = response.json()["dev_otp"]
    client.post("/api/v2/auth/verify-email", json={"email": email, "code": otp})
    assert client.post("/api/v2/auth/logout").status_code == 200
    assert client.get("/api/v2/auth/me").status_code == 401

    login = client.post("/api/v2/auth/login", json={"email": email, "password": PASSWORD}).json()
    client.post("/api/v2/auth/login/verify-otp", json={
        "challenge_token": login["challenge_token"], "code": login["dev_otp"]})
    assert client.get("/api/v2/auth/me").status_code == 200
    all_out = client.post("/api/v2/auth/logout-all")
    assert all_out.status_code == 200
    assert all_out.json()["revoked_count"] >= 1
    assert client.get("/api/v2/auth/me").status_code == 401


def test_google_not_configured_returns_503(client):
    response = client.get("/api/v2/auth/google/start")
    assert response.status_code == 503
    assert response.json()["error"]["code"] == "GOOGLE_OAUTH_NOT_CONFIGURED"


def test_me_returns_contract_fields(client, user_factory):
    from conftest import ONBOARDING

    user_factory(onboarding=ONBOARDING)
    me = client.get("/api/v2/auth/me").json()
    for key in ("id", "email", "role", "full_name", "usage_type", "profession_group",
                "onboarding_completed", "theme_preference", "email_marketing_opt_in",
                "in_app_notifications_enabled"):
        assert key in me, key
    assert me["role"] == "user"
    assert me["theme_preference"] == "system"
    assert me["onboarding_completed"] is True
