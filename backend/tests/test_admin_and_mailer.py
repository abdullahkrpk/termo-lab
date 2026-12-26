from __future__ import annotations

import sqlite3

from backend import db as db_module
from conftest import ONBOARDING, PASSWORD, TERMS, unique_email


def test_admin_endpoints_require_admin_role(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    for method, path in [
        ("get", "/api/v2/admin/tickets"),
        ("post", "/api/v2/admin/notifications"),
        ("post", "/api/v2/admin/emails/send"),
        ("get", "/api/v2/admin/logs/emails"),
    ]:
        response = client.post(path, json={}) if method == "post" else client.get(path)
        assert response.status_code == 403, path
        assert response.json()["error"]["code"] == "ADMIN_REQUIRED"


def test_admin_endpoints_require_session(client):
    client.cookies.clear()
    assert client.get("/api/v2/admin/logs/emails").status_code == 401


def test_admin_tickets_list_and_update(client, user_factory, admin_client):
    user_factory(onboarding=ONBOARDING)
    created = client.post("/api/v2/support/tickets", json={
        "category": "support", "subject": "Yardım", "message": "Sorun var."}).json()
    admin, _ = admin_client
    listing = admin.get("/api/v2/admin/tickets").json()
    assert listing["total"] == 1
    updated = admin.patch(f"/api/v2/admin/tickets/{created['id']}", json={
        "status": "resolved", "admin_note": "Çözüldü."})
    assert updated.status_code == 200
    assert updated.json()["status"] == "resolved"
    assert updated.json()["admin_note"] == "Çözüldü."
    filtered = admin.get("/api/v2/admin/tickets", params={"status": "resolved"}).json()
    assert filtered["total"] == 1


def test_admin_custom_email_only_to_opt_in(client, admin_client):
    # 2 pazarlama izni acik + 1 kapali kullanici
    for marketing in (True, True, False):
        email = unique_email("mail")
        created = client.post("/api/v2/auth/register", json={
            "email": email, "password": PASSWORD, "terms_accepted": True,
            "terms_version": TERMS, "email_marketing_opt_in": marketing})
        code = created.json()["dev_otp"]
        client.post("/api/v2/auth/verify-email", json={"email": email, "code": code})
        client.post("/api/v2/auth/logout")
    admin, _ = admin_client
    response = admin.post("/api/v2/admin/emails/send", json={
        "target_type": "all", "subject": "Duyuru", "body_html": "<p>Yeni sürüm</p>",
        "body_text": "Yeni sürüm"})
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["template_key"] == "admin_custom"
    with sqlite3.connect(str(db_module.db_path())) as conn:
        total = conn.execute("SELECT COUNT(*) FROM users").fetchone()[0]
        opt_in = conn.execute(
            "SELECT COUNT(*) FROM users WHERE email_marketing_opt_in = 1").fetchone()[0]
    assert body["sent_count"] == opt_in
    assert body["skipped_opt_out"] == total - opt_in


def test_admin_email_bodies_never_injected_into_security_templates():
    from backend import mailer

    result = mailer.render("login_otp", code="123456")
    assert result.html.count("<span") >= 6
    assert "123456" in result.text
    assert "kampanya" not in result.html.lower()


def test_five_templates_render_html_and_text():
    from backend import mailer

    for key in ("register_verify", "login_otp", "password_reset"):
        result = mailer.render(key, code="654321")
        assert "<!doctype html>" in result.html
        assert "654321" in result.text
        assert result.html.count("<span") >= 6
        assert result.subject
    welcome = mailer.render("welcome", name="Ayşe")
    assert "Ayşe" in welcome.html
    custom = mailer.render("admin_custom", subject="Duyuru", body_html="<p>Merhaba</p>")
    assert "Merhaba" in custom.html and "Merhaba" in custom.text


def test_email_logs_written_on_every_send(client, user_factory):
    from backend import mailer

    email = unique_email("logs")
    user_factory(email=email, onboarding=ONBOARDING)
    with sqlite3.connect(str(db_module.db_path())) as conn:
        conn.row_factory = sqlite3.Row
        rows = conn.execute(
            "SELECT template_name, status, recipient_email FROM email_logs "
            "WHERE recipient_email = ? ORDER BY created_at", (email,)).fetchall()
    templates = [row["template_name"] for row in rows]
    assert "register_verify" in templates and "welcome" in templates
    assert all(row["status"] in {"sent", "failed", "dev_preview"} for row in rows)


def test_admin_logs_endpoint_filters(client, admin_client):
    admin, _ = admin_client
    response = admin.get("/api/v2/admin/logs/emails", params={"template_key": "welcome"})
    assert response.status_code == 200
    body = response.json()
    assert all(item["template_name"] == "welcome" for item in body["items"])
    assert admin.get("/api/v2/admin/logs/emails",
                     params={"status": "failed"}).status_code == 200
