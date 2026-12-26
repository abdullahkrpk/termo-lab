from __future__ import annotations

import sqlite3

from backend import db as db_module
from conftest import ONBOARDING, PASSWORD, TERMS, unique_email

DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."

TOOL_PAYLOADS = {
    "radiator": {"heat_loss_W": 1850.0},
    "pipe": {"load_kW": 12.0, "delta_T_c": 20.0, "cp_kJ_kgC": 4.2,
             "rho_kg_m3": 1000.0, "pipe_material": "steel", "max_velocity_m_s": 0.8},
    "boiler": {"total_heat_loss_kcal_h": 10000.0, "safety_factor": 0.1, "dhw_load_kW": 0.0},
    "ufh": {"area_m2": 100.0, "spacing_cm": 15.0},
    "heat-pump": {"building_loss_kW": 12.0},
    "pressure-pump": {"inner_diameter_m": 0.02, "length_m": 30.0, "flow_rate_L_s": 1.2,
                      "sum_zeta": 5.0, "heat_load_W": 12000.0, "critical_head_mSS": 3.0},
    "natural-gas": {"inner_diameter_mm": 26.0, "equivalent_length_m": 25.0,
                    "flow_rate_Nm3_h": 4.0},
}


def test_all_seven_tools_run_through_rust(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    for tool, payload in TOOL_PAYLOADS.items():
        response = client.post("/api/v2/calc/tool", json={"tool": tool, "payload": payload})
        assert response.status_code == 200, (tool, response.text)
        body = response.json()
        assert body["disclaimer"] == DISCLAIMER
        assert body["tool"] == tool


def test_engine_hash_and_consent_storage(client):
    email = unique_email("hash")
    register = client.post("/api/v2/auth/register", json={
        "email": email, "password": PASSWORD, "terms_accepted": True,
        "terms_version": TERMS, "email_marketing_opt_in": False})
    otp = register.json()["dev_otp"]
    with sqlite3.connect(str(db_module.db_path())) as conn:
        password_hash, user_id = conn.execute(
            "SELECT password_hash, id FROM users WHERE email = ?", (email,)).fetchone()
        code_hash = conn.execute(
            "SELECT code_hash FROM otp_codes WHERE user_id = ? AND purpose='register_verify'",
            (user_id,)).fetchone()[0]
    assert password_hash.startswith("$argon2id$")
    assert PASSWORD not in password_hash
    assert len(code_hash) == 64 and code_hash != otp
    int(code_hash, 16)


def test_schema_has_no_company_or_mmo_columns(client):
    with sqlite3.connect(str(db_module.db_path())) as conn:
        columns = {row[1] for row in conn.execute("PRAGMA table_info(users)")}
    assert "full_name" in columns and "profession_group" in columns
    for forbidden in ("company", "chamber_no", "mmo_no", "default_province"):
        assert forbidden not in columns
    assert "usage_type" in columns and "role" in columns


def test_schema_is_v3_with_new_tables(client):
    with sqlite3.connect(str(db_module.db_path())) as conn:
        tables = {row[0] for row in conn.execute(
            "SELECT name FROM sqlite_master WHERE type='table'")}
        version = conn.execute("PRAGMA user_version").fetchone()[0]
    assert version == 3
    assert {"otp_codes", "notifications", "support_tickets", "email_logs"} <= tables
    assert not {"email_verifications", "password_reset_tokens"} & tables


def test_flagged_bozcaada_suggestion_carries_windy_region(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = client.post("/api/v2/projects", json={
        "name": "Bozcaada Ev", "settlement_name": "Bozcaada",
        "district": "Bozcaada", "province": "Çanakkale"}).json()
    room = client.post(f"/api/v2/projects/{project['id']}/rooms",
                       json={"name": "Salon", "indoor_temp_c": 22.0}).json()
    client.post(f"/api/v2/projects/{project['id']}/rooms/{room['id']}/elements", json={
        "symbol": "DD", "gross_area_m2": 12.0, "deducted_area_m2": 2.0,
        "k_kcal_m2h_c": 0.45, "adjacent_temp_c": -3.0})
    response = client.post(f"/api/v2/projects/{project['id']}/calculate",
                           json={"confirm_flagged_settlement": True})
    assert response.status_code == 200, response.text
    warnings = response.json()["result"]["warnings"]
    flagged = [w for w in warnings if w["code"] == "FLAGGED_SETTLEMENT"]
    assert flagged
    assert flagged[0]["suggested_temp_c"] == -3
    assert flagged[0]["suggested_windy_region"] is True


def test_engine_library_files_exist_and_load():
    from backend import rust_bridge

    bridge = rust_bridge.get_bridge()
    assert bridge.path.exists()
    data = bridge.reference()
    assert len(data["settlements"]) == 548
    assert len(data["materials"]) == 190


def test_frontend_served_from_same_origin(client):
    response = client.get("/")
    assert response.status_code == 200
    assert "text/html" in response.headers["content-type"]
    assert client.get("/onboarding.html").status_code == 200
