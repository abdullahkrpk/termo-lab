from __future__ import annotations

from conftest import ONBOARDING, PASSWORD, unique_email


def test_onboarding_requires_auth(client):
    client.cookies.clear()
    assert client.put("/api/v2/profile", json=ONBOARDING).status_code == 401


def test_onboarding_three_fields(client, user_factory):
    user_factory()
    response = client.put("/api/v2/profile", json=ONBOARDING)
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["full_name"] == "Ayşe Yılmaz"
    assert body["usage_type"] == "Ticari"
    assert body["profession_group"] == "Makina Mühendisi"
    assert body["onboarding_completed"] is True


def test_onboarding_post_alias(client, user_factory):
    user_factory()
    assert client.post("/api/v2/profile", json={**ONBOARDING, "usage_type": "Bireysel"}).status_code == 200


def test_onboarding_forbids_company_mmo_province(client, user_factory):
    user_factory()
    for forbidden in ("company", "chamber_no", "mmo_no", "default_province"):
        response = client.put("/api/v2/profile", json={**ONBOARDING, forbidden: "x"})
        assert response.status_code == 422, forbidden
        assert response.json()["error"]["code"] == "VALIDATION_ERROR"


def test_onboarding_requires_usage_type(client, user_factory):
    user_factory()
    response = client.put("/api/v2/profile", json={
        "full_name": "Ali Veli", "profession_group": "Diğer"})
    assert response.status_code == 422


def test_onboarding_rejects_invalid_usage_type(client, user_factory):
    user_factory()
    response = client.put("/api/v2/profile", json={**ONBOARDING, "usage_type": "Kisisel"})
    assert response.status_code == 422


def test_onboarding_name_normalization_and_limits(client, user_factory):
    user_factory()
    spaced = client.put("/api/v2/profile",
                        json={**ONBOARDING, "full_name": "  Ali   Veli  "})
    assert spaced.status_code == 200
    assert spaced.json()["full_name"] == "Ali Veli"
    assert client.put("/api/v2/profile", json={**ONBOARDING, "full_name": "A"}).status_code == 422
    assert client.put("/api/v2/profile",
                      json={**ONBOARDING, "full_name": "A" * 81}).status_code == 422


def test_all_six_profession_groups(client, user_factory):
    groups = ["Makina Mühendisi", "Tesisat Ustası / Tekniker", "Mimar / İnşaat",
              "Firma / Taahhüt", "Öğrenci / Akademik", "Diğer"]
    for group in groups:
        user_factory()
        response = client.put("/api/v2/profile",
                              json={**ONBOARDING, "profession_group": group})
        assert response.status_code == 200, group


def test_projects_blocked_until_onboarding(client, user_factory):
    user_factory()
    response = client.get("/api/v2/projects")
    assert response.status_code == 403
    assert response.json()["error"]["code"] == "ONBOARDING_REQUIRED"
    client.put("/api/v2/profile", json=ONBOARDING)
    assert client.get("/api/v2/projects").status_code == 200


def test_welcome_email_logged_once(client, user_factory):
    import sqlite3
    from backend import db as db_module

    email = unique_email("welcome")
    user_factory(email=email)
    client.put("/api/v2/profile", json=ONBOARDING)
    client.put("/api/v2/profile", json=ONBOARDING)
    with sqlite3.connect(str(db_module.db_path())) as conn:
        count = conn.execute(
            "SELECT COUNT(*) FROM email_logs e JOIN users u ON u.id = e.user_id "
            "WHERE u.email = ? AND e.template_name = 'welcome'", (email,)).fetchone()[0]
    assert count == 1
