from __future__ import annotations

import sqlite3

from backend import db as db_module
from conftest import ONBOARDING, PASSWORD, unique_email


def test_preferences_update_and_theme(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    response = client.patch("/api/v2/profile/preferences", json={
        "theme_preference": "dark", "email_marketing_opt_in": True,
        "in_app_notifications_enabled": False})
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["theme_preference"] == "dark"
    assert body["email_marketing_opt_in"] is True
    assert body["in_app_notifications_enabled"] is False
    assert client.patch("/api/v2/profile/preferences",
                        json={"theme_preference": "neon"}).status_code == 422


def test_change_password_revokes_sessions(client, user_factory):
    email = unique_email("changepw")
    user_factory(email=email, onboarding=ONBOARDING)
    response = client.post("/api/v2/profile/change-password", json={
        "current_password": PASSWORD, "new_password": "YeniSifre456"})
    assert response.status_code == 200, response.text
    assert response.json()["sessions_revoked"] is True
    assert client.get("/api/v2/auth/me").status_code == 401
    login = client.post("/api/v2/auth/login", json={"email": email, "password": "YeniSifre456"})
    assert login.status_code == 200 and login.json()["next_step"] == "login_otp"


def test_change_password_wrong_current(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    response = client.post("/api/v2/profile/change-password", json={
        "current_password": "YanlisSifre1", "new_password": "YeniSifre456"})
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "INVALID_CREDENTIALS"


def test_delete_account_requires_phrase_and_password(client, user_factory):
    email = unique_email("delete")
    user_factory(email=email, onboarding=ONBOARDING)
    wrong_phrase = client.request("DELETE", "/api/v2/profile/account",
                                  json={"confirm_phrase": "SIL", "password": PASSWORD})
    assert wrong_phrase.status_code == 422
    assert wrong_phrase.json()["error"]["code"] == "CONFIRM_PHRASE_MISMATCH"
    wrong_password = client.request("DELETE", "/api/v2/profile/account", json={
        "confirm_phrase": "HESABIMI SIL", "password": "YanlisSifre1"})
    assert wrong_password.status_code == 422
    assert wrong_password.json()["error"]["code"] == "INVALID_CREDENTIALS"


def test_delete_account_cascades_and_anonymizes_email_logs(client, user_factory):
    email = unique_email("cascade")
    user_factory(email=email, onboarding=ONBOARDING)
    project = client.post("/api/v2/projects", json={"name": "Silinecek", "settlement_name": "ANKARA"}).json()
    ticket = client.post("/api/v2/support/tickets", json={
        "category": "bug", "subject": "Test", "message": "Silinecek talep"})
    assert ticket.status_code == 201
    with sqlite3.connect(str(db_module.db_path())) as conn:
        user_id = conn.execute("SELECT id FROM users WHERE email = ?", (email,)).fetchone()[0]
    response = client.request("DELETE", "/api/v2/profile/account", json={
        "confirm_phrase": "hesabimi sil", "password": PASSWORD})
    assert response.status_code == 200, response.text
    assert response.json()["deleted"] is True
    assert client.get("/api/v2/auth/me").status_code == 401
    with sqlite3.connect(str(db_module.db_path())) as conn:
        assert conn.execute("SELECT COUNT(*) FROM users WHERE email = ?", (email,)).fetchone()[0] == 0
        assert conn.execute("SELECT COUNT(*) FROM projects WHERE user_id = ?", (user_id,)).fetchone()[0] == 0
        assert conn.execute("SELECT COUNT(*) FROM support_tickets WHERE user_id = ?", (user_id,)).fetchone()[0] == 0
        logs = conn.execute(
            "SELECT user_id, recipient_email FROM email_logs WHERE template_name IN "
            "('register_verify','welcome') AND recipient_email LIKE 'deleted_%@silindi.invalid'"
        ).fetchall()
        assert logs, "email_logs anonimlestirilmeliydi"
        assert all(row[0] is None for row in logs)
        import hashlib
        expected = "deleted_" + hashlib.sha256(email.encode()).hexdigest()[:16] + "@silindi.invalid"
        assert any(row[1] == expected for row in logs)
        assert conn.execute("SELECT COUNT(*) FROM email_logs WHERE recipient_email = ?",
                            (email,)).fetchone()[0] == 0


def test_account_delete_requires_auth(client):
    client.cookies.clear()
    response = client.request("DELETE", "/api/v2/profile/account",
                              json={"confirm_phrase": "HESABIMI SIL"})
    assert response.status_code == 401


def test_guide_content(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    body = client.get("/api/v2/guide/content").json()
    assert body["usage_guide"] and body["ts_summary"] and body["faq"]


def test_support_ticket_create_and_list(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    created = client.post("/api/v2/support/tickets", json={
        "category": "bug", "subject": "Rapor hatası", "message": "PDF boş geliyor."})
    assert created.status_code == 201, created.text
    assert created.json()["status"] == "open"
    mine = client.get("/api/v2/support/tickets/mine").json()
    assert mine["total"] == 1 and mine["items"][0]["subject"] == "Rapor hatası"
    other = client.post("/api/v2/support/tickets", json={
        "category": "other", "subject": "x", "message": "y"})
    assert other.status_code == 201
    assert client.get("/api/v2/support/tickets/mine").json()["total"] == 2


def test_support_requires_auth(client):
    client.cookies.clear()
    assert client.get("/api/v2/support/tickets/mine").status_code == 401


def test_notifications_empty_state(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    assert client.get("/api/v2/notifications").json() == {
        "unread_count": 0, "critical_banners": [], "items": []}


def test_admin_sends_notification_and_user_reads(client, user_factory, admin_client):
    user_factory(onboarding=ONBOARDING)
    admin, _ = admin_client
    sent = admin.post("/api/v2/admin/notifications", json={
        "target_type": "all", "title": "Bak?m", "body": "Bu gece bak?m var.",
        "priority": "critical_banner"})
    assert sent.status_code == 201, sent.text
    data = client.get("/api/v2/notifications").json()
    assert data["unread_count"] == 1
    assert data["critical_banners"][0]["title"] == "Bak?m"
    notification_id = data["items"][0]["id"]
    read = client.post(f"/api/v2/notifications/{notification_id}/read").json()
    assert read["unread_count"] == 0
    assert client.get("/api/v2/notifications", params={"unread_only": True}).json()["unread_count"] == 0
    assert client.post("/api/v2/notifications/read-all").json()["unread_count"] == 0


def test_admin_targets_single_user_only(client, user_factory, admin_client):
    other = user_factory(onboarding=ONBOARDING)
    admin, _ = admin_client
    target_id = other["user"]["id"]
    sent = admin.post("/api/v2/admin/notifications", json={
        "target_type": "user", "target_value": target_id,
        "title": "Sana ?zel", "body": "Tek kullan?c?"})
    assert sent.json()["recipient_count"] == 1
    assert client.get("/api/v2/notifications").json()["unread_count"] == 1
    assert admin.get("/api/v2/notifications").json()["unread_count"] == 0
