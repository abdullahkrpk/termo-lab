from __future__ import annotations

import sqlite3

import pytest

from backend import db as db_module
from conftest import ONBOARDING, unique_email


def _project(client, **overrides):
    payload = {"name": "Test Daire", "province": "Ankara", "district": "Çankaya",
               "settlement_name": "ANKARA", "design_temp_c": -12.0,
               "windy_region": True, "operation_mode": 1, "total_floors": 5}
    payload.update(overrides)
    response = client.post("/api/v2/projects", json=payload)
    assert response.status_code == 201, response.text
    return response.json()


def _room_with_window(client, project_id):
    room = client.post(f"/api/v2/projects/{project_id}/rooms", json={
        "name": "Salon", "indoor_temp_c": 22.0, "floor_no": 4, "orientation": "KB"})
    assert room.status_code == 201, room.text
    room_id = room.json()["id"]
    element = client.post(f"/api/v2/projects/{project_id}/rooms/{room_id}/elements", json={
        "symbol": "DD", "orientation": "KB", "gross_area_m2": 18.2,
        "deducted_area_m2": 4.2, "k_kcal_m2h_c": 0.4564, "adjacent_temp_c": -12.0})
    assert element.status_code == 201, element.text
    return room_id, element.json()["id"]


def test_new_user_has_zero_projects(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    response = client.get("/api/v2/projects")
    assert response.status_code == 200
    assert response.json() == {"items": [], "total": 0}


def test_project_search_and_filter(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    _project(client, name="Ankara Villa", province="Ankara")
    _project(client, name="İzmir Daire", province="İzmir", settlement_name="İZMİR",
             design_temp_c=0.0)
    hit = client.get("/api/v2/projects", params={"q": "Villa"}).json()
    assert hit["total"] == 1 and hit["items"][0]["name"] == "Ankara Villa"
    by_province = client.get("/api/v2/projects", params={"province": "İzmir"}).json()
    assert by_province["total"] == 1
    assert client.get("/api/v2/projects", params={"q": "yok"}).json()["total"] == 0


def test_project_autosave_patch(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    original = project["updated_at"]
    patched = client.patch(f"/api/v2/projects/{project['id']}", json={
        "name": "Güncel Daire", "design_temp_c": -9.0})
    assert patched.status_code == 200, patched.text
    body = patched.json()
    assert body["name"] == "Güncel Daire"
    assert body["design_temp_c"] == -9.0
    assert body["updated_at"] >= original


def test_project_duplicate_copies_rooms_and_elements(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    _room_with_window(client, project["id"])
    response = client.post(f"/api/v2/projects/{project['id']}/duplicate")
    assert response.status_code == 201, response.text
    copy = response.json()
    assert copy["name"].endswith("(Kopya)")
    detail = client.get(f"/api/v2/projects/{copy['id']}").json()
    assert len(detail["rooms"]) == 1
    assert len(detail["elements"]) == 1
    assert detail["elements"][0]["gross_area_m2"] == 18.2


def test_project_delete_is_confirmed_by_client_and_scoped(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    assert client.delete(f"/api/v2/projects/{project['id']}").status_code == 200
    assert client.get("/api/v2/projects", params={}).json()["total"] == 0


def test_idor_other_user_gets_404(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    user_factory(onboarding=ONBOARDING)
    assert client.get(f"/api/v2/projects/{project['id']}").status_code == 404
    assert client.patch(f"/api/v2/projects/{project['id']}", json={"name": "x"}).status_code == 404
    assert client.delete(f"/api/v2/projects/{project['id']}").status_code == 404
    assert client.post(f"/api/v2/projects/{project['id']}/rooms",
                       json={"name": "X"}).status_code == 404


def test_room_element_crud_and_net_area_guard(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    room_id, element_id = _room_with_window(client, project["id"])
    detail = client.get(f"/api/v2/projects/{project['id']}").json()
    assert len(detail["rooms"]) == 1 and len(detail["elements"]) == 1
    bad = client.post(f"/api/v2/projects/{project['id']}/rooms/{room_id}/elements", json={
        "symbol": "DD", "gross_area_m2": 4.0, "deducted_area_m2": 4.0, "k_kcal_m2h_c": 0.5})
    assert bad.status_code == 422
    assert bad.json()["error"]["code"] == "INVALID_NET_AREA"
    assert client.post(f"/api/v2/projects/{project['id']}/rooms/{room_id}/elements",
                       json={"symbol": "X99", "gross_area_m2": 4.0,
                             "k_kcal_m2h_c": 0.5}).status_code == 422
    assert client.delete(
        f"/api/v2/projects/{project['id']}/rooms/{room_id}/elements/{element_id}"
    ).status_code == 200


def test_reference_locations_and_flagged(client, user_factory):
    assert client.get("/api/v2/reference/locations").status_code == 401
    assert client.get("/api/v2/reference/materials").status_code == 401
    user_factory(onboarding=ONBOARDING)
    body = client.get("/api/v2/reference/locations").json()
    assert body["count"] == 548
    flagged = {item["name"] for item in body["locations"] if item["is_flagged"]}
    assert {"Kahta", "Bozcaada", "Kuşadası", "Yunak"} <= flagged
    for item in body["locations"]:
        if item["name"] in {"Bozcaada", "Kuşadası"}:
            assert item["suggested_windy_region"] is True
    assert client.get("/api/v2/reference/materials").json()["count"] == 190


def test_calculate_rust_snapshot_and_disclaimer(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    _room_with_window(client, project["id"])
    response = client.post(f"/api/v2/projects/{project['id']}/calculate")
    assert response.status_code == 200, response.text
    body = response.json()
    assert body["disclaimer"].startswith("Ön hesaplama sonucudur")
    assert body["result"]["total_Qh_W"] > 0
    assert body["result"]["boiler"]["recommended_standard_kW"] > 0
    with sqlite3.connect(str(db_module.db_path())) as conn:
        count, disclaimer = conn.execute(
            "SELECT COUNT(*), MAX(disclaimer) FROM calculation_snapshots WHERE project_id = ?",
            (project["id"],)).fetchone()
    assert count == 1 and disclaimer.startswith("Ön hesaplama")


def test_flagged_settlement_requires_confirmation(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client, settlement_name="Bozcaada", district="Bozcaada",
                       province="Çanakkale", design_temp_c=None, windy_region=False)
    _room_with_window(client, project["id"])
    blocked = client.post(f"/api/v2/projects/{project['id']}/calculate")
    assert blocked.status_code == 422
    assert blocked.json()["error"]["code"] == "FLAGGED_SETTLEMENT_OVERRIDE"
    approved = client.post(f"/api/v2/projects/{project['id']}/calculate",
                           json={"confirm_flagged_settlement": True})
    assert approved.status_code == 200, approved.text
    codes = {w["code"] for w in approved.json()["result"]["warnings"]}
    assert "FLAGGED_SETTLEMENT" in codes


def test_calc_tool_and_unknown_tool(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    response = client.post("/api/v2/calc/tool",
                           json={"tool": "radiator", "payload": {"heat_loss_W": 1850.0}})
    assert response.status_code == 200
    assert response.json()["disclaimer"].startswith("Ön hesaplama")
    unknown = client.post("/api/v2/calc/tool", json={"tool": "yok", "payload": {}})
    assert unknown.status_code == 422
    assert unknown.json()["error"]["code"] == "UNKNOWN_TOOL"


def test_report_escaped_and_read_only(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client, name="<script>alert(1)</script> Daire")
    _room_with_window(client, project["id"])
    assert client.post(f"/api/v2/projects/{project['id']}/calculate").status_code == 200
    with sqlite3.connect(str(db_module.db_path())) as conn:
        before = conn.execute("SELECT COUNT(*) FROM calculation_snapshots").fetchone()[0]
    report = client.get(f"/api/v2/projects/{project['id']}/report")
    assert report.status_code == 200
    assert "<script>alert(1)</script>" not in report.text
    assert "&lt;script&gt;" in report.text
    assert "Ön hesaplama sonucudur" in report.text
    assert "Firma" not in report.text and "MMO" not in report.text
    with sqlite3.connect(str(db_module.db_path())) as conn:
        after = conn.execute("SELECT COUNT(*) FROM calculation_snapshots").fetchone()[0]
    assert before == after


def test_report_before_calculation_409(client, user_factory):
    user_factory(onboarding=ONBOARDING)
    project = _project(client)
    assert client.get(f"/api/v2/projects/{project['id']}/report").status_code == 409


def test_security_headers_and_body_limit(client):
    response = client.get("/api/v2/reference/materials")
    assert response.headers["X-Content-Type-Options"] == "nosniff"
    assert response.headers["X-Frame-Options"] == "DENY"
    huge = "A" * (257 * 1024)
    too_big = client.post("/api/v2/auth/login", json={"email": "a@b.co", "password": huge})
    assert too_big.status_code == 413
    assert too_big.json()["error"]["code"] == "PAYLOAD_TOO_LARGE"
