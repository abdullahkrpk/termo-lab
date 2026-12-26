"""V2 FastAPI sunucusu (v3 sozlesmesi).

5 asama: AUTH, ONBOARDING, MAIN, PROFILE, ADMIN_SYS.

- Misafir erisim yok (401).
- Tum fizik hesaplari Rust `isi-kaybi-engine` uzerinden.
- Onboarding: full_name + usage_type + profession_group (firma/MMO yasak).
- OTP: ortak `otp_codes`, 10 dk TTL, max 5 deneme, 60 sn resend.
"""

from __future__ import annotations

import base64
import json
import math
import os
import re
import sqlite3
import uuid
from contextlib import asynccontextmanager, closing
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Literal
from urllib.parse import urlencode

import httpx
from fastapi import Depends, FastAPI, HTTPException, Request, Response
from fastapi.exceptions import RequestValidationError
from fastapi.responses import HTMLResponse, JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, ConfigDict, Field, field_validator
from starlette.exceptions import HTTPException as StarletteHTTPException

from . import db, mailer, rust_bridge, security
from .security import SESSION_COOKIE

DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."
PROFESSION_GROUPS = [
    "Makina Mühendisi",
    "Tesisat Ustası / Tekniker",
    "Mimar / İnşaat",
    "Firma / Taahhüt",
    "Öğrenci / Akademik",
    "Diğer",
]
USAGE_TYPES = ["Ticari", "Bireysel"]
SYMBOLS = ["DD", "İD", "Ta", "Dö", "TP", "ÇP", "ÇCP", "İK", "DK", "BK"]
FLAGGED = {"Kahta", "Bozcaada", "Kuşadası", "Yunak"}
TOOLS = {"radiator", "pipe", "boiler", "ufh", "heat-pump", "pressure-pump",
         "natural-gas", "u-value"}
FRONTEND_DIR = Path(__file__).resolve().parents[1] / "frontend"
GUIDE_CONTENT_PATH = FRONTEND_DIR / "guide_content.json"
MAX_BODY_BYTES = 256 * 1024
EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
TERMS_RE = re.compile(r"^v\d+\.\d+-\d{4}-\d{2}$")
IS_PRODUCTION = security.IS_PRODUCTION
ALLOW_DEV_OTP = security.ALLOW_DEV_OTP
CSP_POLICY = (
    "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; "
    "script-src 'self'; font-src 'self'; object-src 'none'; base-uri 'self'; "
    "frame-ancestors 'none'"
)
GENERIC_SUBJECT = {
    "register_verify": "E-posta adresini doğrula",
    "login_otp": "Giriş doğrulama kodun",
    "password_reset": "Şifre sıfırlama kodun",
    "welcome": "Isı Kaybı'na hoş geldin",
    "admin_custom": "Isı Kaybı duyurusu",
}


def now() -> datetime:
    return datetime.now(timezone.utc)


def iso(moment: datetime) -> str:
    return moment.strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_iso(value: str) -> datetime:
    return datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)


def dev_otp(value: str | None) -> dict[str, str]:
    if not ALLOW_DEV_OTP or value is None:
        return {}
    return {"dev_otp": value}


def error(code: str, message: str, status: int, details: dict | None = None,
          headers: dict[str, str] | None = None) -> JSONResponse:
    return JSONResponse(
        {"error": {"code": code, "message": message, "details": details or {}}},
        status_code=status,
        headers=headers,
    )


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


# ------------------------------- schemas --------------------------------
class RegisterBody(StrictModel):
    email: str = Field(min_length=3, max_length=254)
    password: str = Field(min_length=8, max_length=128)
    terms_accepted: bool = False
    terms_version: str | None = None
    email_marketing_opt_in: bool = False

    @field_validator("email")
    @classmethod
    def clean_email(cls, value: str) -> str:
        value = security.normalize_email(value)
        if not EMAIL_RE.match(value):
            raise ValueError("Geçerli bir e-posta adresi girin.")
        return value


class EmailBody(StrictModel):
    email: str = Field(min_length=3, max_length=254)

    @field_validator("email")
    @classmethod
    def clean_email(cls, value: str) -> str:
        return security.normalize_email(value)


class VerifyEmailBody(EmailBody):
    code: str = Field(min_length=6, max_length=6, pattern=r"^\d{6}$")


class ResendBody(EmailBody):
    purpose: Literal["register_verify", "login_otp", "password_reset"]


class LoginBody(EmailBody):
    password: str = Field(min_length=1, max_length=128)


class LoginVerifyBody(StrictModel):
    challenge_token: str = Field(min_length=10, max_length=2000)
    code: str = Field(min_length=6, max_length=6, pattern=r"^\d{6}$")


class ForgotVerifyBody(VerifyEmailBody):
    pass


class ResetPasswordBody(StrictModel):
    reset_token: str = Field(min_length=10, max_length=2000)
    new_password: str = Field(min_length=8, max_length=128)


class ProfileBody(StrictModel):
    full_name: str = Field(min_length=2, max_length=80)
    usage_type: Literal["Ticari", "Bireysel"]
    profession_group: Literal[
        "Makina Mühendisi",
        "Tesisat Ustası / Tekniker",
        "Mimar / İnşaat",
        "Firma / Taahhüt",
        "Öğrenci / Akademik",
        "Diğer",
    ]

    @field_validator("full_name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        value = " ".join(value.split())
        if not 2 <= len(value) <= 80:
            raise ValueError("Ad soyad 2-80 karakter olmalıdır.")
        return value


class PreferencesBody(StrictModel):
    theme_preference: Literal["light", "dark", "system"] | None = None
    email_marketing_opt_in: bool | None = None
    in_app_notifications_enabled: bool | None = None


class ChangePasswordBody(StrictModel):
    current_password: str = Field(min_length=1, max_length=128)
    new_password: str = Field(min_length=8, max_length=128)


class DeleteAccountBody(StrictModel):
    confirm_phrase: str = Field(min_length=1, max_length=40)
    password: str | None = Field(default=None, max_length=128)


class ProjectCreate(StrictModel):
    name: str = Field(min_length=1, max_length=160)
    province: str | None = None
    district: str | None = None
    settlement_name: str | None = None
    design_temp_c: float | None = None
    windy_region: bool = False
    operation_mode: int | None = Field(default=None, ge=1, le=3)
    total_floors: int | None = Field(default=None, ge=1, le=200)
    regime: str = "75/65/20"
    unit: Literal["W", "kW", "kcal/h"] = "W"
    settlement_override_note: str | None = None

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("Proje adı boş olamaz.")
        return value


class ProjectPatch(StrictModel):
    name: str | None = Field(default=None, min_length=1, max_length=160)
    province: str | None = None
    district: str | None = None
    settlement_name: str | None = None
    design_temp_c: float | None = None
    windy_region: bool | None = None
    operation_mode: int | None = Field(default=None, ge=1, le=3)
    total_floors: int | None = Field(default=None, ge=1, le=200)
    regime: str | None = None
    unit: Literal["W", "kW", "kcal/h"] | None = None
    settlement_override_note: str | None = None


class CalculateBody(StrictModel):
    confirm_flagged_settlement: bool = False
    settlement_override_note: str | None = None


class RoomCreate(StrictModel):
    name: str = Field(min_length=1, max_length=120)
    floor_no: int | None = None
    indoor_temp_c: float | None = None
    area_m2: float | None = Field(default=None, gt=0)
    height_m: float | None = Field(default=None, gt=0)
    orientation: str | None = None
    corner_two_window_walls: bool = False
    building_exposure: str | None = None
    building_layout: str | None = None
    radiator_pref: dict[str, Any] | None = None


class ElementCreate(StrictModel):
    symbol: str
    orientation: str | None = None
    gross_area_m2: float = Field(ge=0)
    deducted_area_m2: float = Field(default=0, ge=0)
    k_kcal_m2h_c: float | None = Field(default=None, ge=0)
    u_w_m2k: float | None = Field(default=None, ge=0)
    adjacent_temp_c: float | None = None
    infiltration: dict[str, Any] | None = None
    layers: list[dict[str, Any]] | None = None


class ToolBody(StrictModel):
    tool: str = Field(min_length=1, max_length=40)
    payload: dict[str, Any]


class SupportBody(StrictModel):
    category: Literal["bug", "support", "feature", "other"]
    subject: str = Field(min_length=1, max_length=200)
    message: str = Field(min_length=1, max_length=8000)


class AdminNotifyBody(StrictModel):
    target_type: Literal["all", "usage_type", "profession_group", "user"]
    target_value: str | None = None
    title: str = Field(min_length=1, max_length=160)
    body: str = Field(min_length=1, max_length=4000)
    priority: Literal["normal", "critical_banner"] = "normal"
    link_url: str | None = Field(default=None, max_length=500)
    expires_at: str | None = None


class AdminEmailBody(StrictModel):
    target_type: Literal["all", "usage_type", "profession_group", "user"]
    target_value: str | None = None
    subject: str = Field(min_length=1, max_length=200)
    body_html: str = Field(min_length=1, max_length=20000)
    body_text: str | None = Field(default=None, max_length=20000)


class AdminTicketPatch(StrictModel):
    status: Literal["open", "in_progress", "resolved", "closed"] | None = None
    admin_note: str | None = Field(default=None, max_length=4000)


# ------------------------------ middleware -------------------------------
def _security_header_pairs(path: str) -> list[tuple[bytes, bytes]]:
    pairs = [
        (b"x-content-type-options", b"nosniff"),
        (b"x-frame-options", b"DENY"),
        (b"referrer-policy", b"strict-origin-when-cross-origin"),
        (b"content-security-policy", CSP_POLICY.encode("utf-8")),
    ]
    if path.startswith("/api/v2"):
        pairs.append((b"cache-control", b"no-store"))
    return pairs


class SecurityHeaders:
    """Saf ASGI middleware.

    - `Content-Length` oncesinde, GERCEK akan bayt sayilir; chunked govde
      256 KB'i asinca uygulama cagrilmadan 413 doner.
    - Guvenlik basliklari ve `/api/v2/*` icin `Cache-Control: no-store` eklenir.
    """

    def __init__(self, app, max_body_bytes: int = MAX_BODY_BYTES) -> None:
        self.app = app
        self.max_body_bytes = max_body_bytes

    @staticmethod
    def _header_dict(scope) -> dict[str, str]:
        return {name.decode("latin-1"): value.decode("latin-1")
                for name, value in _security_header_pairs(scope.get("path", ""))}

    async def __call__(self, scope, receive, send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return

        declared = dict(scope.get("headers") or []).get(b"content-length")
        if declared and declared.isdigit() and int(declared) > self.max_body_bytes:
            response = error("PAYLOAD_TOO_LARGE", "Gövde 256 KB sınırını aşıyor.", 413,
                             headers=self._header_dict(scope))
            await response(scope, receive, send)
            return

        chunks: list[bytes] = []
        total = 0
        while True:
            message = await receive()
            if message["type"] != "http.request":
                # Baglanti koptu: govde tamamlanmadan uygulamaya devam etme.
                chunks = []
                break
            body = message.get("body", b"") or b""
            total += len(body)
            if total > self.max_body_bytes:
                response = error("PAYLOAD_TOO_LARGE", "Gövde 256 KB sınırını aşıyor.", 413,
                                 headers=self._header_dict(scope))
                await response(scope, receive, send)
                return
            chunks.append(body)
            if not message.get("more_body", False):
                break
        buffered = b"".join(chunks)
        replayed = False

        async def replay_receive():
            nonlocal replayed
            if not replayed:
                replayed = True
                return {"type": "http.request", "body": buffered, "more_body": False}
            return await receive()

        async def send_with_headers(message):
            if message["type"] == "http.response.start":
                existing = {name.lower() for name, _ in message.get("headers", [])}
                headers = list(message.get("headers", []))
                for name, value in _security_header_pairs(scope.get("path", "")):
                    if name not in existing:
                        headers.append((name, value))
                message = dict(message)
                message["headers"] = headers
            await send(message)

        await self.app(scope, replay_receive, send_with_headers)


# ------------------------------- helpers --------------------------------
def user_public(row: sqlite3.Row) -> dict[str, Any]:
    return {
        "id": row["id"],
        "email": row["email"],
        "email_verified": bool(row["email_verified"]),
        "role": row["role"],
        "full_name": row["full_name"],
        "usage_type": row["usage_type"],
        "profession_group": row["profession_group"],
        "onboarding_completed": bool(row["onboarding_completed"]),
        "theme_preference": row["theme_preference"],
        "email_marketing_opt_in": bool(row["email_marketing_opt_in"]),
        "in_app_notifications_enabled": bool(row["in_app_notifications_enabled"]),
        "terms_version": row["terms_version"],
        "terms_accepted_at": row["terms_accepted_at"],
    }


def set_session_cookie(response: Response, token: str) -> None:
    response.set_cookie(
        SESSION_COOKIE, token, max_age=security.SESSION_TTL_SECONDS,
        httponly=True, samesite="lax", secure=IS_PRODUCTION, path="/",
    )


def clear_session_cookie(response: Response) -> None:
    response.delete_cookie(SESSION_COOKIE, path="/")


def create_session(conn: sqlite3.Connection, user_id: str, request: Request | None = None) -> str:
    token = security.new_session_token()
    created = now()
    expires = created + timedelta(seconds=security.SESSION_TTL_SECONDS)
    device = None
    ip = None
    if request is not None:
        device = (request.headers.get("user-agent") or "")[:200] or None
        ip = request.client.host if request.client else None
    conn.execute(
        "INSERT INTO sessions (id, user_id, token_hash, device_info, ip_address, "
        "created_at, expires_at) VALUES (?, ?, ?, ?, ?, ?, ?)",
        (f"ses_{uuid.uuid4()}", user_id, security.sha256_hex(token), device, ip,
         iso(created), iso(expires)),
    )
    return token


def find_user(conn: sqlite3.Connection, email: str) -> sqlite3.Row | None:
    return conn.execute("SELECT * FROM users WHERE email = ?", (email,)).fetchone()


def latest_otp(conn: sqlite3.Connection, user_id: str, purpose: str) -> sqlite3.Row | None:
    return conn.execute(
        "SELECT * FROM otp_codes WHERE user_id = ? AND purpose = ? "
        "AND used_at IS NULL AND invalidated_at IS NULL "
        "ORDER BY created_at DESC LIMIT 1",
        (user_id, purpose),
    ).fetchone()


def issue_otp(conn: sqlite3.Connection, user: sqlite3.Row, purpose: str,
              request: Request | None = None) -> str:
    # Onceki kullanilmamis kodlari iptal et.
    conn.execute(
        "UPDATE otp_codes SET invalidated_at = ? WHERE user_id = ? AND purpose = ? "
        "AND used_at IS NULL AND invalidated_at IS NULL",
        (iso(now()), user["id"], purpose),
    )
    created = now()
    expires = created + timedelta(seconds=security.OTP_TTL_SECONDS)
    ip = request.client.host if request and request.client else None
    agent = (request.headers.get("user-agent") or "")[:200] if request else None
    for _ in range(5):
        code = security.new_otp()
        try:
            conn.execute(
                "INSERT INTO otp_codes (id, user_id, purpose, code_hash, created_at, "
                "expires_at, sent_ip, user_agent) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                (f"otp_{uuid.uuid4()}", user["id"], purpose, security.sha256_hex(code),
                 iso(created), iso(expires), ip, agent),
            )
            return code
        except sqlite3.IntegrityError:
            continue
    raise RuntimeError("OTP üretilemedi.")


def cooldown_remaining(conn: sqlite3.Connection, user_id: str, purpose: str) -> int:
    row = conn.execute(
        "SELECT created_at FROM otp_codes WHERE user_id = ? AND purpose = ? "
        "ORDER BY created_at DESC LIMIT 1",
        (user_id, purpose),
    ).fetchone()
    if row is None:
        return 0
    elapsed = (now() - parse_iso(row["created_at"])).total_seconds()
    return max(0, math.ceil(security.RESEND_COOLDOWN_SECONDS - elapsed))


def effective_cooldown(conn: sqlite3.Connection, email: str, purpose: str,
                       user: sqlite3.Row | None) -> int:
    """DB + bellek ici soguma: kayitsiz e-postada da ayni davranis."""
    remaining = security.resend_remaining(purpose, email)
    if user is not None:
        remaining = max(remaining, cooldown_remaining(conn, user["id"], purpose))
    return remaining


def send_otp_mail(conn: sqlite3.Connection, user: sqlite3.Row, purpose: str,
                  code: str, request: Request | None = None) -> None:
    device = None
    if request is not None:
        device = (request.headers.get("user-agent") or "")[:120] or None
    mailer.send(conn, purpose, user["email"], user_id=user["id"], code=code, device=device)


def check_otp(conn: sqlite3.Connection, user_id: str, purpose: str, code: str,
              request: Request | None = None) -> tuple[bool, JSONResponse | None]:
    # OTP dogrulama denemeleri de hiz sinirina tabidir (kullanici + IP).
    ip = request.client.host if request is not None and request.client else "local"
    for key in (f"{user_id}|{ip}", f"user:{user_id}"):
        if security.otp_limiter.hit(key):
            return False, error(
                "RATE_LIMITED", "Çok fazla doğrulama denemesi. Lütfen sonra tekrar deneyin.",
                429, {"retry_after_seconds": security.OTP_TTL_SECONDS},
                {"Retry-After": str(security.OTP_TTL_SECONDS)},
            )
    record = latest_otp(conn, user_id, purpose)
    if record is None:
        last = conn.execute(
            "SELECT * FROM otp_codes WHERE user_id = ? AND purpose = ? "
            "ORDER BY created_at DESC LIMIT 1", (user_id, purpose)).fetchone()
        if last is not None and last["attempt_count"] >= security.OTP_MAX_ATTEMPTS:
            return False, error("OTP_MAX_ATTEMPTS",
                                "\u00c7ok fazla hatal\u0131 deneme. Yeni kod isteyin.", 422)
        return False, error("OTP_INVALID", "Kod ge\u00e7ersiz. Yeni kod isteyin.", 422)
    if record["expires_at"] <= iso(now()):
        conn.execute("UPDATE otp_codes SET invalidated_at = ? WHERE id = ?",
                     (iso(now()), record["id"]))
        return False, error("OTP_EXPIRED", "Kodun süresi doldu. Yeni kod isteyin.", 422)
    if record["attempt_count"] >= security.OTP_MAX_ATTEMPTS:
        conn.execute("UPDATE otp_codes SET invalidated_at = ? WHERE id = ?",
                     (iso(now()), record["id"]))
        return False, error("OTP_MAX_ATTEMPTS", "Çok fazla hatalı deneme. Yeni kod isteyin.", 422)
    if not security.constant_time_equal(record["code_hash"], security.sha256_hex(code)):
        attempts = record["attempt_count"] + 1
        invalidated = iso(now()) if attempts >= security.OTP_MAX_ATTEMPTS else None
        conn.execute("UPDATE otp_codes SET attempt_count = ?, invalidated_at = COALESCE(?, invalidated_at) "
                     "WHERE id = ?", (attempts, invalidated, record["id"]))
        if attempts >= security.OTP_MAX_ATTEMPTS:
            return False, error("OTP_MAX_ATTEMPTS", "Çok fazla hatalı deneme. Yeni kod isteyin.", 422)
        return False, error("OTP_INVALID", "Kod geçersiz. Kalan deneme: "
                            f"{security.OTP_MAX_ATTEMPTS - attempts}.", 422,
                            {"remaining_attempts": security.OTP_MAX_ATTEMPTS - attempts})
    conn.execute("UPDATE otp_codes SET used_at = ? WHERE id = ?", (iso(now()), record["id"]))
    return True, None


def current_user(request: Request) -> sqlite3.Row:
    token = request.cookies.get(SESSION_COOKIE)
    if not token:
        raise HTTPException(status_code=401, detail="UNAUTHORIZED")
    with closing(db.connect()) as conn:
        row = conn.execute(
            "SELECT u.* FROM sessions s JOIN users u ON u.id = s.user_id "
            "WHERE s.token_hash = ? AND s.revoked_at IS NULL AND s.expires_at > ?",
            (security.sha256_hex(token), iso(now())),
        ).fetchone()
    if row is None:
        raise HTTPException(status_code=401, detail="UNAUTHORIZED")
    return row


def onboarded_user(user: sqlite3.Row = Depends(current_user)) -> sqlite3.Row:
    if not user["onboarding_completed"]:
        raise HTTPException(status_code=403, detail="ONBOARDING_REQUIRED")
    return user


def admin_user(user: sqlite3.Row = Depends(current_user)) -> sqlite3.Row:
    if user["role"] != "admin":
        raise HTTPException(status_code=403, detail="ADMIN_REQUIRED")
    return user


def require_project(conn: sqlite3.Connection, project_id: str, user_id: str) -> sqlite3.Row:
    row = conn.execute(
        "SELECT * FROM projects WHERE id = ? AND user_id = ?", (project_id, user_id)
    ).fetchone()
    if row is None:
        raise HTTPException(status_code=404, detail="NOT_FOUND")
    return row


def require_room(conn: sqlite3.Connection, project_id: str, room_id: str,
                 user_id: str) -> sqlite3.Row:
    row = conn.execute(
        "SELECT r.* FROM rooms r JOIN projects p ON p.id = r.project_id "
        "WHERE r.id = ? AND r.project_id = ? AND p.user_id = ?",
        (room_id, project_id, user_id),
    ).fetchone()
    if row is None:
        raise HTTPException(status_code=404, detail="NOT_FOUND")
    return row


def recipient_rows(conn: sqlite3.Connection, target_type: str, target_value: str | None) -> list[sqlite3.Row]:
    if target_type == "all":
        return conn.execute("SELECT * FROM users").fetchall()
    if target_type == "user":
        if not target_value:
            raise HTTPException(status_code=422, detail="TARGET_REQUIRED")
        row = conn.execute(
            "SELECT * FROM users WHERE id = ? OR email = ?",
            (target_value, security.normalize_email(target_value)),
        ).fetchone()
        return [row] if row else []
    column = "usage_type" if target_type == "usage_type" else "profession_group"
    return conn.execute(f"SELECT * FROM users WHERE {column} = ?", (target_value,)).fetchall()


def engine_flagged_names() -> set[str]:
    try:
        data = rust_bridge.reference()
        return {item["name"] for item in data.get("settlements", []) if item.get("is_flagged")}
    except Exception:
        return FLAGGED


def build_engine_payload(conn: sqlite3.Connection, project: sqlite3.Row) -> dict[str, Any]:
    rooms = conn.execute(
        "SELECT * FROM rooms WHERE project_id = ? ORDER BY rowid", (project["id"],)
    ).fetchall()
    payload_rooms = []
    for room in rooms:
        elements = conn.execute(
            "SELECT * FROM building_elements WHERE room_id = ? ORDER BY rowid", (room["id"],)
        ).fetchall()
        engine_elements = []
        for element in elements:
            k_value = element["k_kcal_m2h_c"]
            if k_value is None and element["u_w_m2k"] is not None:
                k_value = float(element["u_w_m2k"]) / 1.163
            if k_value is None:
                continue
            item: dict[str, Any] = {
                "symbol": element["symbol"],
                "orientation": element["orientation"],
                "gross_area_m2": element["gross_area_m2"],
                "deducted_area_m2": element["deducted_area_m2"],
                "K_kcal_m2hC": k_value,
                "adjacent_temp_c": element["adjacent_temp_c"],
            }
            if element["infiltration_json"]:
                item["infiltration"] = json.loads(element["infiltration_json"])
            engine_elements.append(item)
        room_item: dict[str, Any] = {
            "id": room["id"],
            "name": room["name"],
            "indoorTempC": room["indoor_temp_c"] if room["indoor_temp_c"] is not None else 20.0,
            "floorNo": room["floor_no"],
            "orientation": room["orientation"],
            "elements": engine_elements,
        }
        if room["radiator_pref_json"]:
            room_item["radiatorPref"] = json.loads(room["radiator_pref_json"])
        payload_rooms.append(room_item)
    payload: dict[str, Any] = {
        "settlementName": project["settlement_name"] or project["district"],
        "designTempC": project["design_temp_c"],
        "windyRegion": bool(project["windy_region"]),
        "operationMode": project["operation_mode"],
        "totalFloors": project["total_floors"],
        "regime": project["regime"] or "75/65/20",
        "rooms": payload_rooms,
    }
    return {key: value for key, value in payload.items() if value is not None}


GUIDE_CONTENT = {
    "usage_guide": [
        {"title": "Yeni hesap başlat", "body": "Ana ekranda Yeni Hesap Başlat ile proje açın."},
        {"title": "Konum", "body": "548 ilçeden seçin; 4 şüpheli ilçede onay paneli açılır."},
        {"title": "Mahal ve eleman", "body": "Mahalleri ve yapı elemanlarını girin."},
        {"title": "Sonuç", "body": "Isı kaybı, radyatör ve boru önerilerini görün; rapor alın."},
    ],
    "ts_summary": [
        {"title": "TS 825", "body": "Binalarda ısı yalıtımı kuralları ve enerji performansı."},
        {"title": "TS 2164", "body": "Isı kaybı hesabı: dış sıcaklık, ZD/ZW/ZH ve sızıntı."},
    ],
    "faq": [
        {"q": "Sonuç resmi proje yerine geçer mi?",
         "a": "Hayır. Ön hesaplamadır; nihai onay yetkili mühendisin sorumluluğundadır."},
        {"q": "Firma adı veya MMO sicil no isteniyor mu?", "a": "Hayır, istenmez ve saklanmaz."},
    ],
}


def load_guide_content() -> dict[str, Any]:
    """Rehber icerigi once frontend/guide_content.json'dan okunur."""
    try:
        with open(GUIDE_CONTENT_PATH, encoding="utf-8") as handle:
            data = json.load(handle)
        if isinstance(data, dict) and data:
            return data
    except (OSError, ValueError):
        pass
    return GUIDE_CONTENT


BLOCKED_TAGS_RE = re.compile(
    r"<\s*(script|iframe|object|embed)\b[^>]*>.*?<\s*/\s*\1\s*>", re.IGNORECASE | re.DOTALL
)
BLOCKED_TAG_LEFTOVER_RE = re.compile(
    r"<\s*/?\s*(script|iframe|object|embed)\b[^>]*>", re.IGNORECASE
)
EVENT_ATTR_RE = re.compile(
    r"[\s/]on[a-z]+\s*=\s*(\"[^\"]*\"|'[^']*'|[^\s>]+)", re.IGNORECASE
)
JS_URL_RE = re.compile(r"javascript\s*:", re.IGNORECASE)


def sanitize_html(value: str) -> str:
    """Admin e-posta govdesinden tehlikeli etiket/oznitelikleri temizler."""
    cleaned = BLOCKED_TAGS_RE.sub("", value)
    cleaned = BLOCKED_TAG_LEFTOVER_RE.sub("", cleaned)
    cleaned = EVENT_ATTR_RE.sub(" ", cleaned)
    return JS_URL_RE.sub("", cleaned)


def create_app() -> FastAPI:
    @asynccontextmanager
    async def lifespan(_: FastAPI):
        db.init_db()
        yield

    app = FastAPI(title="Isı Kaybı V2 API", version="2.1.0", docs_url=None,
                  redoc_url=None, lifespan=lifespan)
    app.add_middleware(SecurityHeaders)

    @app.exception_handler(StarletteHTTPException)
    async def http_error(request: Request, exc: StarletteHTTPException):
        detail = exc.detail if isinstance(exc.detail, str) else "ERROR"
        messages = {
            "UNAUTHORIZED": "Oturum bulunamadı. Lütfen giriş yapın.",
            "ONBOARDING_REQUIRED": "Devam etmek için profilinizi tamamlayın.",
            "ADMIN_REQUIRED": "Bu alan yalnızca yöneticilere açıktır.",
            "NOT_FOUND": "Kayıt bulunamadı.",
        }
        return error(detail, messages.get(detail, detail), exc.status_code)

    @app.exception_handler(RequestValidationError)
    async def validation_error(request: Request, exc: RequestValidationError):
        return error("VALIDATION_ERROR", "Gönderilen alanlar geçersiz.", 422,
                     {"errors": json.loads(json.dumps(exc.errors(), default=str))})

    # ------------------------------- AUTH --------------------------------
    @app.post("/api/v2/auth/register", status_code=201)
    def register(body: RegisterBody, request: Request):
        if not body.terms_accepted:
            return error("TERMS_NOT_ACCEPTED", "KVKK aydınlatma metni ve kullanım koşullarını onaylayın.", 422)
        if not body.terms_version or not TERMS_RE.match(body.terms_version):
            return error("TERMS_VERSION_OUTDATED", "Koşul sürümü geçersiz; metni yenileyip tekrar onaylayın.", 422)
        if not security.constant_time_equal(body.terms_version, security.ACTIVE_TERMS_VERSION):
            return error("TERMS_VERSION_OUTDATED", "Koşul metni güncellendi; yeniden onaylayın.", 422)
        if security.register_limiter.hit(body.email):
            return error(
                "RATE_LIMITED", "Çok fazla deneme. Lütfen sonra tekrar deneyin.", 429,
                {"retry_after_seconds": security.register_limiter.window},
                {"Retry-After": str(security.register_limiter.window)},
            )

        with closing(db.connect()) as conn, conn:
            user = find_user(conn, body.email)
            if user is not None and user["email_verified"]:
                # Enumeration korumasi: dogrulanmis hesapta 409 sizdirmak yerine
                # yeni satir acmadan, mail atmadan ayni notr 201 yaniti doner.
                return {
                    "next_step": "verify_email",
                    "email": body.email,
                    "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS,
                    "expires_in_seconds": security.OTP_TTL_SECONDS,
                }
            if user is None:
                created = iso(now())
                conn.execute(
                    "INSERT INTO users (id, email, email_verified, password_hash, terms_accepted_at, "
                    "terms_version, email_marketing_opt_in, created_at, updated_at) "
                    "VALUES (?, ?, 0, ?, ?, ?, ?, ?, ?)",
                    (f"usr_{uuid.uuid4()}", body.email, security.hash_password(body.password),
                     iso(now()), security.ACTIVE_TERMS_VERSION,
                     1 if body.email_marketing_opt_in else 0, created, created),
                )
                user = find_user(conn, body.email)
            else:
                conn.execute(
                    "UPDATE users SET password_hash = ?, terms_accepted_at = ?, terms_version = ?, "
                    "email_marketing_opt_in = ?, updated_at = ? WHERE id = ?",
                    (security.hash_password(body.password), iso(now()),
                     security.ACTIVE_TERMS_VERSION, 1 if body.email_marketing_opt_in else 0,
                     iso(now()), user["id"]),
                )
                user = find_user(conn, body.email)
            remaining = effective_cooldown(conn, body.email, "register_verify", user)
            if remaining == 0:
                code = issue_otp(conn, user, "register_verify", request)
                send_otp_mail(conn, user, "register_verify", code, request)
                security.mark_resend("register_verify", body.email)
            else:
                code = None
        return {
            "next_step": "verify_email",
            "email": body.email,
            "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS,
            "expires_in_seconds": security.OTP_TTL_SECONDS,
            **dev_otp(code),
        }

    @app.post("/api/v2/auth/verify-email")
    def verify_email(body: VerifyEmailBody, response: Response, request: Request):
        with closing(db.connect()) as conn, conn:
            user = find_user(conn, body.email)
            if user is None:
                return error("OTP_INVALID", "Kod geçersiz. Yeni kod isteyin.", 422)
            ok, failure = check_otp(conn, user["id"], "register_verify", body.code, request)
            if not ok:
                return failure
            conn.execute("UPDATE users SET email_verified = 1, updated_at = ? WHERE id = ?",
                         (iso(now()), user["id"]))
            token = create_session(conn, user["id"], request)
            user = find_user(conn, body.email)
        set_session_cookie(response, token)
        return {
            "verified": True,
            "next_step": "onboarding" if not user["onboarding_completed"] else "home",
            "user": user_public(user),
        }

    @app.post("/api/v2/auth/resend-code")
    def resend_code(body: ResendBody, request: Request):
        with closing(db.connect()) as conn, conn:
            user = find_user(conn, body.email)
            remaining = effective_cooldown(conn, body.email, body.purpose, user)
            if remaining > 0:
                # Bilinen ve bilinmeyen e-posta ayni soguma davranisini gorur.
                return error("OTP_RESEND_COOLDOWN", "Yeni kod için biraz bekleyin.", 429,
                             {"retry_after_seconds": remaining},
                             {"Retry-After": str(remaining)})
            security.mark_resend(body.purpose, body.email)
            if user is None:
                return {"sent": True, "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS}
            if body.purpose == "login_otp" and not user["email_verified"]:
                return error("EMAIL_NOT_VERIFIED", "Önce e-postanızı doğrulayın.", 403)
            code = issue_otp(conn, user, body.purpose, request)
            send_otp_mail(conn, user, body.purpose, code, request)
        return {
            "sent": True,
            "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS,
            **dev_otp(code),
        }

    @app.post("/api/v2/auth/login")
    def login(body: LoginBody, request: Request):
        key = f"{body.email}|{request.client.host if request.client else 'local'}"
        if security.login_limiter.hit(key):
            return error(
                "RATE_LIMITED", "Çok fazla giriş denemesi. Lütfen sonra tekrar deneyin.", 429,
                {"retry_after_seconds": security.login_limiter.window},
                {"Retry-After": str(security.login_limiter.window)},
            )
        with closing(db.connect()) as conn, conn:
            user = find_user(conn, body.email)
            if user is None:
                # Bilinmeyen e-postada da Argon2 maliyeti odenir (zamanlama sizintisi yok).
                security.verify_password(security.DUMMY_PASSWORD_HASH, body.password)
                return error("UNAUTHORIZED", "E-posta veya şifre hatalı.", 401)
            if not security.verify_password(user["password_hash"], body.password):
                return error("UNAUTHORIZED", "E-posta veya şifre hatalı.", 401)
            if not user["email_verified"]:
                remaining = effective_cooldown(conn, body.email, "register_verify", user)
                code = None
                if remaining == 0:
                    code = issue_otp(conn, user, "register_verify", request)
                    send_otp_mail(conn, user, "register_verify", code, request)
                    security.mark_resend("register_verify", body.email)
                return {
                    "next_step": "verify_email",
                    "email": body.email,
                    "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS,
                    **dev_otp(code),
                }
            remaining = effective_cooldown(conn, body.email, "login_otp", user)
            code = None
            otp_row = latest_otp(conn, user["id"], "login_otp")
            if remaining == 0 or otp_row is None:
                code = issue_otp(conn, user, "login_otp", request)
                send_otp_mail(conn, user, "login_otp", code, request)
                security.mark_resend("login_otp", body.email)
                otp_row = latest_otp(conn, user["id"], "login_otp")
            challenge = security.sign_payload(
                {"uid": user["id"], "otp": otp_row["id"], "p": "login"},
                security.CHALLENGE_TTL_SECONDS,
            )
        security.login_limiter.reset(key)
        return {
            "next_step": "login_otp",
            "challenge_token": challenge,
            "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS,
            "expires_in_seconds": security.OTP_TTL_SECONDS,
            **dev_otp(code),
        }

    @app.post("/api/v2/auth/login/verify-otp")
    def login_verify(body: LoginVerifyBody, response: Response, request: Request):
        data = security.verify_payload(body.challenge_token)
        if data is None or data.get("p") != "login":
            return error("OTP_INVALID", "Doğrulama oturumu geçersiz. Yeniden giriş yapın.", 422)
        with closing(db.connect()) as conn, conn:
            user = conn.execute("SELECT * FROM users WHERE id = ?", (data["uid"],)).fetchone()
            if user is None:
                return error("OTP_INVALID", "Doğrulama oturumu geçersiz.", 422)
            record = conn.execute(
                "SELECT * FROM otp_codes WHERE id = ? AND user_id = ? AND purpose = 'login_otp'",
                (data["otp"], user["id"]),
            ).fetchone()
            if record is None:
                return error("OTP_INVALID", "Doğrulama oturumu geçersiz.", 422)
            ok, failure = check_otp(conn, user["id"], "login_otp", body.code, request)
            if not ok:
                return failure
            token = create_session(conn, user["id"], request)
            user = conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone()
            next_step = "home" if user["onboarding_completed"] else "onboarding"
        set_session_cookie(response, token)
        return {"authenticated": True, "next_step": next_step, "user": user_public(user)}

    @app.get("/api/v2/auth/me")
    def me(user: sqlite3.Row = Depends(current_user)):
        return user_public(user)

    @app.post("/api/v2/auth/logout")
    def logout(request: Request, response: Response):
        token = request.cookies.get(SESSION_COOKIE)
        if token:
            with closing(db.connect()) as conn, conn:
                conn.execute("UPDATE sessions SET revoked_at = ? WHERE token_hash = ? "
                             "AND revoked_at IS NULL",
                             (iso(now()), security.sha256_hex(token)))
        clear_session_cookie(response)
        return {"logged_out": True}

    @app.post("/api/v2/auth/logout-all")
    def logout_all(response: Response, user: sqlite3.Row = Depends(current_user)):
        with closing(db.connect()) as conn, conn:
            cursor = conn.execute(
                "UPDATE sessions SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL",
                (iso(now()), user["id"]),
            )
            count = cursor.rowcount
        clear_session_cookie(response)
        return {"revoked_count": count, "next_step": "login"}

    @app.post("/api/v2/auth/forgot-password")
    def forgot_password(body: EmailBody, request: Request):
        code = None
        neutral = {
            "message": "Eğer bu e-posta sistemde kayıtlıysa 6 haneli doğrulama kodu gönderildi.",
            "resend_cooldown_seconds": security.RESEND_COOLDOWN_SECONDS,
        }
        with closing(db.connect()) as conn, conn:
            user = find_user(conn, body.email)
            remaining = effective_cooldown(conn, body.email, "password_reset", user)
            if remaining > 0:
                # Soguma icinde 429 sizdirmak yerine kayitsiz hesapla ayni notr yanit.
                return neutral
            security.mark_resend("password_reset", body.email)
            if user is not None:
                code = issue_otp(conn, user, "password_reset", request)
                send_otp_mail(conn, user, "password_reset", code, request)
        return {**neutral, **dev_otp(code)}

    @app.post("/api/v2/auth/forgot-password/verify-code")
    def forgot_verify(body: ForgotVerifyBody, request: Request):
        with closing(db.connect()) as conn, conn:
            user = find_user(conn, body.email)
            if user is None:
                return error("OTP_INVALID", "Kod geçersiz. Yeni kod isteyin.", 422)
            record = latest_otp(conn, user["id"], "password_reset")
            if record is None:
                return error("OTP_INVALID", "Kod geçersiz. Yeni kod isteyin.", 422)
            ok, failure = check_otp(conn, user["id"], "password_reset", body.code, request)
            if not ok:
                return failure
            reset_token = security.sign_payload(
                {"uid": user["id"], "otp": record["id"], "p": "reset"},
                security.CHALLENGE_TTL_SECONDS,
            )
        return {"valid": True, "reset_token": reset_token}

    @app.post("/api/v2/auth/reset-password")
    def reset_password(body: ResetPasswordBody, response: Response):
        data = security.verify_payload(body.reset_token)
        if data is None or data.get("p") != "reset":
            return error("INVALID_RESET_TOKEN", "Sıfırlama oturumu geçersiz. Yeni kod isteyin.", 422)
        with closing(db.connect()) as conn, conn:
            # Reset token yalnizca dogrulanmis, kullanilmis ve henuz iptal
            # edilmemis password_reset OTP kaydina baglidir.
            record = conn.execute(
                "SELECT id FROM otp_codes WHERE id = ? AND user_id = ? "
                "AND purpose = 'password_reset' AND used_at IS NOT NULL "
                "AND invalidated_at IS NULL",
                (data.get("otp"), data["uid"]),
            ).fetchone()
            if record is None:
                return error("OTP_INVALID",
                             "Sıfırlama kodu geçersiz veya daha önce kullanıldı. Yeni kod isteyin.", 422)
            stamp = iso(now())
            conn.execute("UPDATE users SET password_hash = ?, updated_at = ? WHERE id = ?",
                         (security.hash_password(body.new_password), stamp, data["uid"]))
            # Ayni transaction: token kesin tek kullanimlik olur.
            conn.execute("UPDATE otp_codes SET invalidated_at = ? WHERE id = ?",
                         (stamp, record["id"]))
            cursor = conn.execute(
                "UPDATE sessions SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL",
                (stamp, data["uid"]),
            )
            revoked = cursor.rowcount
        clear_session_cookie(response)
        return {"password_updated": True, "sessions_revoked": True, "revoked_count": revoked,
                "next_step": "login"}

    # ----------------------------- Google ---------------------------------
    def google_config():
        client_id = os.environ.get("GOOGLE_CLIENT_ID")
        client_secret = os.environ.get("GOOGLE_CLIENT_SECRET")
        redirect_uri = os.environ.get("GOOGLE_REDIRECT_URI",
                                      "http://127.0.0.1:8082/api/v2/auth/google/callback")
        if not client_id or not client_secret:
            return None
        return client_id, client_secret, redirect_uri

    def google_unavailable():
        return error("GOOGLE_OAUTH_NOT_CONFIGURED",
                     "Google ile giriş için sunucuda Google OAuth istemci bilgileri henüz tanımlanmadı.", 503)

    @app.get("/api/v2/auth/google/start")
    def google_start(request: Request):
        config = google_config()
        if config is None:
            return google_unavailable()
        client_id, _, redirect_uri = config
        state = security.new_session_token()
        verifier = security.new_session_token()
        import hashlib
        challenge = base64.urlsafe_b64encode(
            hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()
        payload = security.sign_payload({"state": state, "verifier": verifier}, 600)
        response = RedirectResponse(
            "https://accounts.google.com/o/oauth2/v2/auth?" + urlencode({
                "client_id": client_id, "redirect_uri": redirect_uri,
                "response_type": "code", "scope": "openid email profile",
                "state": state, "code_challenge": challenge,
                "code_challenge_method": "S256", "prompt": "select_account",
            })
        )
        response.set_cookie("ik_oauth", payload, max_age=600, httponly=True,
                            samesite="lax", secure=IS_PRODUCTION)
        return response

    @app.get("/api/v2/auth/google/callback")
    def google_callback(request: Request, code: str | None = None, state: str | None = None):
        config = google_config()
        if config is None:
            return google_unavailable()
        client_id, client_secret, redirect_uri = config
        raw = request.cookies.get("ik_oauth")
        data = security.verify_payload(raw) if raw else None
        if not code or not state or data is None or not security.constant_time_equal(str(data.get("state")), state):
            return error("OAUTH_STATE_INVALID", "Oturum doğrulanamadı.", 400)
        with httpx.Client(timeout=15) as client:
            token_response = client.post("https://oauth2.googleapis.com/token", data={
                "code": code, "client_id": client_id, "client_secret": client_secret,
                "redirect_uri": redirect_uri, "grant_type": "authorization_code",
                "code_verifier": data.get("verifier"),
            })
            if token_response.status_code != 200:
                return error("OAUTH_FAILED", "Google oturumu açılamadı.", 400)
            info = client.get("https://openidconnect.googleapis.com/v1/userinfo",
                              headers={"Authorization": f"Bearer {token_response.json().get('access_token')}"})
            if info.status_code != 200:
                return error("OAUTH_FAILED", "Google profili alınamadı.", 400)
            claims = info.json()
        email = security.normalize_email(claims.get("email", ""))
        sub = claims.get("sub")
        if not email or not sub:
            return error("OAUTH_FAILED", "Google hesabı eksik bilgi döndürdü.", 400)
        if claims.get("email_verified") is not True:
            return error("GOOGLE_EMAIL_UNVERIFIED",
                         "Google hesabınızın e-posta adresi doğrulanmamış. Doğrulayıp tekrar deneyin.",
                         403)
        with closing(db.connect()) as conn, conn:
            # 1) Once (provider, provider_user_id) baglantisi aranir.
            user = conn.execute(
                "SELECT u.* FROM oauth_accounts o JOIN users u ON u.id = o.user_id "
                "WHERE o.provider = 'google' AND o.provider_user_id = ?", (sub,)
            ).fetchone()
            if user is None:
                user = find_user(conn, email)
                if user is None:
                    created = iso(now())
                    conn.execute(
                        "INSERT INTO users (id, email, email_verified, password_hash, terms_accepted_at, "
                        "terms_version, created_at, updated_at) VALUES (?, ?, 1, NULL, ?, ?, ?, ?)",
                        (f"usr_{uuid.uuid4()}", email, iso(now()), security.ACTIVE_TERMS_VERSION,
                         created, created),
                    )
                    user = find_user(conn, email)
                elif not user["email_verified"]:
                    # Pre-hijacking korumasi: onceki dogrulanmamis hesabin
                    # sifresi silinir, bekleyen kodlari iptal edilir.
                    stamp = iso(now())
                    conn.execute(
                        "UPDATE users SET password_hash = NULL, email_verified = 1, "
                        "updated_at = ? WHERE id = ?", (stamp, user["id"]))
                    conn.execute(
                        "UPDATE otp_codes SET invalidated_at = ? WHERE user_id = ? "
                        "AND used_at IS NULL AND invalidated_at IS NULL", (stamp, user["id"]))
                    user = conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone()
                # email_verified == 1 ise Google dogruladigi icin guvenli eslesme.
                conn.execute("INSERT INTO oauth_accounts (id, provider, provider_user_id, user_id, created_at) "
                             "VALUES (?, 'google', ?, ?, ?)",
                             (f"oau_{uuid.uuid4()}", sub, user["id"], iso(now())))
            token = create_session(conn, user["id"], request)
            next_step = "home" if user["onboarding_completed"] else "onboarding"
        response = RedirectResponse(f"/?next={next_step}")
        set_session_cookie(response, token)
        response.delete_cookie("ik_oauth", path="/")
        return response

    # ----------------------------- PROFILE --------------------------------
    def save_profile(body: ProfileBody, user: sqlite3.Row):
        with closing(db.connect()) as conn, conn:
            first_time = not user["onboarding_completed"]
            conn.execute(
                "UPDATE users SET full_name = ?, usage_type = ?, profession_group = ?, "
                "onboarding_completed = 1, updated_at = ? WHERE id = ?",
                (body.full_name, body.usage_type, body.profession_group, iso(now()), user["id"]),
            )
            updated = conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone()
            if first_time:
                mailer.send(conn, "welcome", updated["email"], user_id=updated["id"],
                            name=updated["full_name"])
        return user_public(updated)

    @app.put("/api/v2/profile")
    def put_profile(body: ProfileBody, user: sqlite3.Row = Depends(current_user)):
        return save_profile(body, user)

    @app.post("/api/v2/profile")
    def post_profile(body: ProfileBody, user: sqlite3.Row = Depends(current_user)):
        return save_profile(body, user)

    @app.patch("/api/v2/profile/preferences")
    def patch_preferences(body: PreferencesBody, user: sqlite3.Row = Depends(current_user)):
        updates: list[str] = []
        values: list[Any] = []
        if body.theme_preference is not None:
            updates.append("theme_preference = ?")
            values.append(body.theme_preference)
        if body.email_marketing_opt_in is not None:
            updates.append("email_marketing_opt_in = ?")
            values.append(1 if body.email_marketing_opt_in else 0)
        if body.in_app_notifications_enabled is not None:
            updates.append("in_app_notifications_enabled = ?")
            values.append(1 if body.in_app_notifications_enabled else 0)
        if not updates:
            return error("VALIDATION_ERROR", "Güncellenecek tercih gönderilmedi.", 422)
        updates.append("updated_at = ?")
        values.append(iso(now()))
        values.append(user["id"])
        with closing(db.connect()) as conn, conn:
            conn.execute(f"UPDATE users SET {', '.join(updates)} WHERE id = ?", values)
            updated = conn.execute("SELECT * FROM users WHERE id = ?", (user["id"],)).fetchone()
        return user_public(updated)

    @app.post("/api/v2/profile/change-password")
    def change_password(body: ChangePasswordBody, response: Response,
                        user: sqlite3.Row = Depends(current_user)):
        if not security.verify_password(user["password_hash"], body.current_password):
            return error("INVALID_CREDENTIALS", "Mevcut şifre hatalı.", 422)
        with closing(db.connect()) as conn, conn:
            conn.execute("UPDATE users SET password_hash = ?, updated_at = ? WHERE id = ?",
                         (security.hash_password(body.new_password), iso(now()), user["id"]))
            conn.execute("UPDATE sessions SET revoked_at = ? WHERE user_id = ? AND revoked_at IS NULL",
                         (iso(now()), user["id"]))
        clear_session_cookie(response)
        return {"changed": True, "sessions_revoked": True, "next_step": "login"}

    @app.delete("/api/v2/profile/account")
    def delete_account(body: DeleteAccountBody, response: Response,
                       request: Request, user: sqlite3.Row = Depends(current_user)):
        if security.normalize_confirm_phrase(body.confirm_phrase) != "HESABIMI SIL":
            return error("CONFIRM_PHRASE_MISMATCH", "Onay için HESABIMI SIL yazın.", 422)
        if user["password_hash"]:
            if not body.password or not security.verify_password(user["password_hash"], body.password):
                return error("INVALID_CREDENTIALS", "Şifre doğrulanamadı.", 422)
        anonymized = "deleted_" + security.sha256_hex(user["email"])[:16] + "@silindi.invalid"
        with closing(db.connect()) as conn, conn:
            logs = conn.execute("SELECT id, template_name FROM email_logs WHERE user_id = ?",
                                (user["id"],)).fetchall()
            for log in logs:
                conn.execute(
                    "UPDATE email_logs SET user_id = NULL, recipient_email = ?, subject = ? "
                    "WHERE id = ?",
                    (anonymized, GENERIC_SUBJECT.get(log["template_name"], "Isı Kaybı bildirimi"),
                     log["id"]),
                )
            conn.execute("DELETE FROM users WHERE id = ?", (user["id"],))
        clear_session_cookie(response)
        return {"deleted": True, "next_step": "login"}

    # ----------------------------- REFERENCE ------------------------------
    @app.get("/api/v2/reference/locations")
    def locations(user: sqlite3.Row = Depends(current_user)):
        data = rust_bridge.reference()
        return {"count": len(data.get("settlements", [])),
                "locations": data.get("settlements", []), "disclaimer": DISCLAIMER}

    @app.get("/api/v2/reference/materials")
    def materials(user: sqlite3.Row = Depends(current_user)):
        data = rust_bridge.reference()
        return {"count": len(data.get("materials", [])),
                "materials": data.get("materials", []), "disclaimer": DISCLAIMER}

    # ------------------------------ PROJECTS ------------------------------
    @app.get("/api/v2/projects")
    def list_projects(q: str | None = None, province: str | None = None,
                      sort: str = "updated_desc", user: sqlite3.Row = Depends(onboarded_user)):
        clauses = ["user_id = ?"]
        values: list[Any] = [user["id"]]
        if q:
            clauses.append("(name LIKE ? OR settlement_name LIKE ? OR district LIKE ?)")
            like = f"%{q}%"
            values.extend([like, like, like])
        if province:
            clauses.append("province = ?")
            values.append(province)
        order = "name ASC" if sort == "name_asc" else "updated_at DESC"
        with closing(db.connect()) as conn:
            rows = conn.execute(f"SELECT * FROM projects WHERE {' AND '.join(clauses)} "
                                f"ORDER BY {order}", values).fetchall()
        return {"items": [dict(row) for row in rows], "total": len(rows)}

    @app.post("/api/v2/projects", status_code=201)
    def create_project(body: ProjectCreate, user: sqlite3.Row = Depends(onboarded_user)):
        stamp = iso(now())
        project_id = f"prj_{uuid.uuid4()}"
        with closing(db.connect()) as conn, conn:
            conn.execute(
                "INSERT INTO projects (id, user_id, name, province, district, settlement_name, "
                "design_temp_c, windy_region, operation_mode, total_floors, regime, unit, "
                "settlement_override_note, created_at, updated_at) "
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (project_id, user["id"], body.name, body.province, body.district,
                 body.settlement_name, body.design_temp_c, 1 if body.windy_region else 0,
                 body.operation_mode, body.total_floors, body.regime, body.unit,
                 body.settlement_override_note, stamp, stamp),
            )
            row = conn.execute("SELECT * FROM projects WHERE id = ?", (project_id,)).fetchone()
        return dict(row)

    @app.get("/api/v2/projects/{project_id}")
    def get_project(project_id: str, user: sqlite3.Row = Depends(onboarded_user)):
        with closing(db.connect()) as conn:
            project = require_project(conn, project_id, user["id"])
            rooms = conn.execute("SELECT * FROM rooms WHERE project_id = ?", (project_id,)).fetchall()
            elements = conn.execute(
                "SELECT e.* FROM building_elements e JOIN rooms r ON r.id = e.room_id "
                "WHERE r.project_id = ?", (project_id,)).fetchall()
            snapshot = conn.execute(
                "SELECT id, total_heat_load_w, calculated_at, disclaimer "
                "FROM calculation_snapshots WHERE project_id = ? "
                "ORDER BY calculated_at DESC, created_at DESC LIMIT 1", (project_id,)
            ).fetchone()
        return {"project": dict(project), "rooms": [dict(r) for r in rooms],
                "elements": [dict(e) for e in elements],
                "latest_snapshot": dict(snapshot) if snapshot is not None else None}

    @app.patch("/api/v2/projects/{project_id}")
    def patch_project(project_id: str, body: ProjectPatch,
                      user: sqlite3.Row = Depends(onboarded_user)):
        data = body.model_dump(exclude_unset=True)
        if not data:
            return error("VALIDATION_ERROR", "Güncellenecek alan gönderilmedi.", 422)
        data["updated_at"] = iso(now())
        columns = ", ".join(f"{key} = ?" for key in data)
        values = [1 if isinstance(v, bool) and k == "windy_region" else v
                  for k, v in data.items()]
        with closing(db.connect()) as conn, conn:
            require_project(conn, project_id, user["id"])
            conn.execute(f"UPDATE projects SET {columns} WHERE id = ?", values + [project_id])
            row = conn.execute("SELECT * FROM projects WHERE id = ?", (project_id,)).fetchone()
        return dict(row)

    @app.post("/api/v2/projects/{project_id}/duplicate", status_code=201)
    def duplicate_project(project_id: str, user: sqlite3.Row = Depends(onboarded_user)):
        stamp = iso(now())
        new_id = f"prj_{uuid.uuid4()}"
        with closing(db.connect()) as conn, conn:
            project = require_project(conn, project_id, user["id"])
            conn.execute(
                "INSERT INTO projects (id, user_id, name, province, district, settlement_name, "
                "design_temp_c, windy_region, operation_mode, total_floors, regime, unit, "
                "settlement_override_note, created_at, updated_at) "
                "SELECT ?, user_id, name || ' (Kopya)', province, district, settlement_name, "
                "design_temp_c, windy_region, operation_mode, total_floors, regime, unit, "
                "settlement_override_note, ?, ? FROM projects WHERE id = ?",
                (new_id, stamp, stamp, project_id),
            )
            for room in conn.execute("SELECT * FROM rooms WHERE project_id = ? ORDER BY rowid",
                                     (project_id,)).fetchall():
                room_id = f"rm_{uuid.uuid4()}"
                conn.execute(
                    "INSERT INTO rooms (id, project_id, name, floor_no, indoor_temp_c, area_m2, "
                    "height_m, orientation, corner_two_window_walls, building_exposure, "
                    "building_layout, radiator_pref_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    (room_id, new_id, room["name"], room["floor_no"], room["indoor_temp_c"],
                     room["area_m2"], room["height_m"], room["orientation"],
                     room["corner_two_window_walls"], room["building_exposure"],
                     room["building_layout"], room["radiator_pref_json"]),
                )
                for element in conn.execute("SELECT * FROM building_elements WHERE room_id = ?",
                                            (room["id"],)).fetchall():
                    conn.execute(
                        "INSERT INTO building_elements (id, room_id, symbol, orientation, gross_area_m2, "
                        "deducted_area_m2, k_kcal_m2h_c, u_w_m2k, adjacent_temp_c, infiltration_json, "
                        "layers_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                        (f"el_{uuid.uuid4()}", room_id, element["symbol"], element["orientation"],
                         element["gross_area_m2"], element["deducted_area_m2"],
                         element["k_kcal_m2h_c"], element["u_w_m2k"], element["adjacent_temp_c"],
                         element["infiltration_json"], element["layers_json"]),
                    )
            row = conn.execute("SELECT * FROM projects WHERE id = ?", (new_id,)).fetchone()
        return dict(row)

    @app.delete("/api/v2/projects/{project_id}")
    def delete_project(project_id: str, user: sqlite3.Row = Depends(onboarded_user)):
        with closing(db.connect()) as conn, conn:
            require_project(conn, project_id, user["id"])
            conn.execute("DELETE FROM projects WHERE id = ?", (project_id,))
        return {"deleted": True}

    @app.post("/api/v2/projects/{project_id}/rooms", status_code=201)
    def add_room(project_id: str, body: RoomCreate,
                 user: sqlite3.Row = Depends(onboarded_user)):
        room_id = f"rm_{uuid.uuid4()}"
        with closing(db.connect()) as conn, conn:
            require_project(conn, project_id, user["id"])
            conn.execute(
                "INSERT INTO rooms (id, project_id, name, floor_no, indoor_temp_c, area_m2, height_m, "
                "orientation, corner_two_window_walls, building_exposure, building_layout, "
                "radiator_pref_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (room_id, project_id, body.name.strip(), body.floor_no, body.indoor_temp_c,
                 body.area_m2, body.height_m, body.orientation,
                 1 if body.corner_two_window_walls else 0, body.building_exposure,
                 body.building_layout,
                 json.dumps(body.radiator_pref, ensure_ascii=False)
                 if body.radiator_pref is not None else None),
            )
            row = conn.execute("SELECT * FROM rooms WHERE id = ?", (room_id,)).fetchone()
        return dict(row)

    @app.delete("/api/v2/projects/{project_id}/rooms/{room_id}")
    def delete_room(project_id: str, room_id: str,
                    user: sqlite3.Row = Depends(onboarded_user)):
        with closing(db.connect()) as conn, conn:
            require_project(conn, project_id, user["id"])
            require_room(conn, project_id, room_id, user["id"])
            conn.execute("DELETE FROM rooms WHERE id = ?", (room_id,))
        return {"deleted": True}

    @app.post("/api/v2/projects/{project_id}/rooms/{room_id}/elements", status_code=201)
    def add_element(project_id: str, room_id: str, body: ElementCreate,
                    user: sqlite3.Row = Depends(onboarded_user)):
        if body.symbol not in SYMBOLS:
            return error("VALIDATION_ERROR", "Geçersiz yapı elemanı sembolü.", 422)
        element_id = f"el_{uuid.uuid4()}"
        with closing(db.connect()) as conn, conn:
            require_project(conn, project_id, user["id"])
            require_room(conn, project_id, room_id, user["id"])
            try:
                conn.execute(
                    "INSERT INTO building_elements (id, room_id, symbol, orientation, gross_area_m2, "
                    "deducted_area_m2, k_kcal_m2h_c, u_w_m2k, adjacent_temp_c, infiltration_json, "
                    "layers_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    (element_id, room_id, body.symbol, body.orientation, body.gross_area_m2,
                     body.deducted_area_m2, body.k_kcal_m2h_c, body.u_w_m2k,
                     body.adjacent_temp_c,
                     json.dumps(body.infiltration, ensure_ascii=False)
                     if body.infiltration is not None else None,
                     json.dumps(body.layers, ensure_ascii=False)
                     if body.layers is not None else None),
                )
            except sqlite3.IntegrityError:
                return error("INVALID_NET_AREA",
                             "Brüt alan, düşülen alandan büyük olmalıdır (net alan > 0).", 422)
            row = conn.execute("SELECT * FROM building_elements WHERE id = ?", (element_id,)).fetchone()
        return dict(row)

    @app.delete("/api/v2/projects/{project_id}/rooms/{room_id}/elements/{el_id}")
    def delete_element(project_id: str, room_id: str, el_id: str,
                       user: sqlite3.Row = Depends(onboarded_user)):
        with closing(db.connect()) as conn, conn:
            require_project(conn, project_id, user["id"])
            require_room(conn, project_id, room_id, user["id"])
            cursor = conn.execute("DELETE FROM building_elements WHERE id = ? AND room_id = ?",
                                  (el_id, room_id))
        if cursor.rowcount == 0:
            raise HTTPException(status_code=404, detail="NOT_FOUND")
        return {"deleted": True}

    # ---------------------------- CALCULATION -----------------------------
    @app.post("/api/v2/projects/{project_id}/calculate")
    def calculate(project_id: str, body: CalculateBody | None = None,
                  user: sqlite3.Row = Depends(onboarded_user)):
        body = body or CalculateBody()
        with closing(db.connect()) as conn, conn:
            project = require_project(conn, project_id, user["id"])
            settlement = project["settlement_name"] or project["district"]
            flagged = engine_flagged_names()
            if settlement and settlement in flagged:
                approved = body.confirm_flagged_settlement or bool(
                    body.settlement_override_note or project["settlement_override_note"])
                if not approved:
                    return error(
                        "FLAGGED_SETTLEMENT_OVERRIDE",
                        f"{settlement} için şüpheli veri onayı gerekir. Onay notu girin veya onaylayın.",
                        422, {"settlement": settlement},
                    )
                if body.settlement_override_note:
                    conn.execute("UPDATE projects SET settlement_override_note = ? WHERE id = ?",
                                 (body.settlement_override_note, project_id))
            payload = build_engine_payload(conn, project)
            try:
                result = rust_bridge.calculate_project(payload)
            except rust_bridge.RustEngineError as exc:
                return error(exc.error_code, exc.message, exc.http_status)
            stamp = iso(now())
            result["disclaimer"] = DISCLAIMER
            result["calculated_at"] = stamp
            snapshot_id = f"snap_{uuid.uuid4()}"
            conn.execute(
                "INSERT INTO calculation_snapshots (id, project_id, result_json, total_heat_load_w, "
                "bom_json, disclaimer, calculated_at, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
                (snapshot_id, project_id, json.dumps(result, ensure_ascii=False),
                 result.get("total_Qh_W"),
                 json.dumps([room.get("radiator") for room in result.get("rooms", [])],
                            ensure_ascii=False),
                 DISCLAIMER, stamp, stamp),
            )
            conn.execute("UPDATE projects SET updated_at = ? WHERE id = ?", (stamp, project_id))
        return {"snapshot_id": snapshot_id, "result": result, "disclaimer": DISCLAIMER}

    @app.post("/api/v2/calc/tool")
    def calc_tool(body: ToolBody, user: sqlite3.Row = Depends(onboarded_user)):
        if body.tool not in TOOLS:
            return error("UNKNOWN_TOOL", f"Bilinmeyen araç: {body.tool}", 422)
        try:
            if body.tool == "u-value":
                result = rust_bridge.u_value(body.payload)
            else:
                result = rust_bridge.run_tool(body.tool, body.payload)
        except rust_bridge.RustEngineError as exc:
            return error(exc.error_code, exc.message, exc.http_status)
        return {"tool": body.tool, "result": result, "disclaimer": DISCLAIMER}

    @app.get("/api/v2/projects/{project_id}/report", response_class=HTMLResponse)
    def report(project_id: str, user: sqlite3.Row = Depends(onboarded_user)):
        from html import escape
        with closing(db.connect()) as conn:
            project = require_project(conn, project_id, user["id"])
            snapshot = conn.execute(
                "SELECT * FROM calculation_snapshots WHERE project_id = ? "
                "ORDER BY calculated_at DESC LIMIT 1", (project_id,)).fetchone()
        if snapshot is None:
            return HTMLResponse(
                "<!doctype html><meta charset='utf-8'><p>Bu proje için henüz hesap yapılmadı.</p>",
                status_code=409)
        result = json.loads(snapshot["result_json"])
        rows = []
        for room in result.get("rooms", []):
            radiator = room.get("radiator") or {}
            qh = room.get("Qh_W") if room.get("Qh_W") is not None else room.get("qh_w")
            rows.append(
                "<tr>"
                f"<td>{escape(str(room.get('room_name') or ''))}</td>"
                f"<td>{float(qh or 0):.0f}</td>"
                f"<td>{escape(str(radiator.get('radiator_type') or ''))}</td>"
                f"<td>{escape(str(radiator.get('piece_count') or ''))}</td>"
                f"<td>{escape(str(radiator.get('total_length_mm') or ''))}</td>"
                "</tr>")
        html = f"""<!doctype html>
<html lang="tr"><head><meta charset="utf-8">
<title>{escape(project['name'])} - Isı Kaybı Raporu</title>
<style>body{{font-family:Georgia,serif;margin:32px;color:#221D15}}
table{{border-collapse:collapse;width:100%;margin-top:16px}}
th,td{{border:1px solid #5C5445;padding:6px 8px;text-align:left;font-size:14px}}
.disclaimer{{margin-top:24px;padding:12px;border:2px solid #8A3B12;font-weight:bold}}</style>
</head><body>
<h1>{escape(project['name'])}</h1>
<p>Konum: {escape(str(project['settlement_name'] or project['district'] or '-'))}</p>
<p>Toplam ısı kaybı: {float(result.get('total_Qh_W') or 0):.0f} W</p>
<table><thead><tr><th>Mahal</th><th>Qh (W)</th><th>Radyatör</th>
<th>Parça</th><th>Toplam boy (mm)</th></tr></thead>
<tbody>{''.join(rows)}</tbody></table>
<p class="disclaimer">{escape(DISCLAIMER)}</p>
</body></html>"""
        return HTMLResponse(html)

    # --------------------------- NOTIFICATIONS ----------------------------
    def unread_count(conn: sqlite3.Connection, user_id: str) -> int:
        return int(conn.execute(
            "SELECT COUNT(*) FROM notifications WHERE user_id = ? AND is_read = 0 "
            "AND (expires_at IS NULL OR expires_at > ?)", (user_id, iso(now()))).fetchone()[0])

    @app.get("/api/v2/notifications")
    def notifications(unread_only: bool = False, user: sqlite3.Row = Depends(current_user)):
        with closing(db.connect()) as conn:
            clause = "user_id = ? AND (expires_at IS NULL OR expires_at > ?)"
            values: list[Any] = [user["id"], iso(now())]
            if unread_only:
                clause += " AND is_read = 0"
            rows = conn.execute(f"SELECT * FROM notifications WHERE {clause} "
                                "ORDER BY created_at DESC LIMIT 200", values).fetchall()
            banners = conn.execute(
                "SELECT * FROM notifications WHERE user_id = ? AND priority = 'critical_banner' "
                "AND (expires_at IS NULL OR expires_at > ?) ORDER BY created_at DESC",
                (user["id"], iso(now()))).fetchall()
            count = unread_count(conn, user["id"])
        items = [{
            "id": row["id"], "title": row["title"], "body": row["body"],
            "priority": row["priority"], "link_url": row["action_url"],
            "is_read": bool(row["is_read"]), "created_at": row["created_at"],
            "expires_at": row["expires_at"],
        } for row in rows]
        return {"unread_count": count, "critical_banners": [item for item in items
                                                            if item["priority"] == "critical_banner"],
                "items": items}

    @app.post("/api/v2/notifications/{notification_id}/read")
    def read_notification(notification_id: str, user: sqlite3.Row = Depends(current_user)):
        with closing(db.connect()) as conn, conn:
            cursor = conn.execute(
                "UPDATE notifications SET is_read = 1, read_at = ? "
                "WHERE id = ? AND user_id = ?", (iso(now()), notification_id, user["id"]))
            if cursor.rowcount == 0:
                raise HTTPException(status_code=404, detail="NOT_FOUND")
            count = unread_count(conn, user["id"])
        return {"id": notification_id, "is_read": True, "unread_count": count}

    @app.post("/api/v2/notifications/read-all")
    def read_all_notifications(user: sqlite3.Row = Depends(current_user)):
        with closing(db.connect()) as conn, conn:
            conn.execute("UPDATE notifications SET is_read = 1, read_at = ? "
                         "WHERE user_id = ? AND is_read = 0", (iso(now()), user["id"]))
        return {"unread_count": 0}

    # ----------------------------- SUPPORT --------------------------------
    @app.get("/api/v2/guide/content")
    def guide(user: sqlite3.Row = Depends(current_user)):
        return load_guide_content()

    @app.post("/api/v2/support/tickets", status_code=201)
    def create_ticket(body: SupportBody, user: sqlite3.Row = Depends(current_user)):
        ticket_id = f"tkt_{uuid.uuid4()}"
        stamp = iso(now())
        with closing(db.connect()) as conn, conn:
            conn.execute(
                "INSERT INTO support_tickets (id, user_id, category, subject, message, status, "
                "created_at, updated_at) VALUES (?, ?, ?, ?, ?, 'open', ?, ?)",
                (ticket_id, user["id"], body.category, body.subject.strip(), body.message.strip(),
                 stamp, stamp),
            )
            row = conn.execute("SELECT * FROM support_tickets WHERE id = ?", (ticket_id,)).fetchone()
        return {"id": row["id"], "status": row["status"], "created_at": row["created_at"]}

    @app.get("/api/v2/support/tickets/mine")
    def my_tickets(user: sqlite3.Row = Depends(current_user)):
        with closing(db.connect()) as conn:
            rows = conn.execute("SELECT * FROM support_tickets WHERE user_id = ? "
                                "ORDER BY created_at DESC", (user["id"],)).fetchall()
        return {"items": [dict(row) for row in rows], "total": len(rows)}

    # ------------------------------ ADMIN ---------------------------------
    @app.get("/api/v2/admin/tickets")
    def admin_tickets(status: str | None = None, user: sqlite3.Row = Depends(admin_user)):
        with closing(db.connect()) as conn:
            if status:
                rows = conn.execute("SELECT t.*, u.email FROM support_tickets t "
                                    "JOIN users u ON u.id = t.user_id WHERE t.status = ? "
                                    "ORDER BY t.created_at DESC", (status,)).fetchall()
            else:
                rows = conn.execute("SELECT t.*, u.email FROM support_tickets t "
                                    "JOIN users u ON u.id = t.user_id "
                                    "ORDER BY t.created_at DESC").fetchall()
        return {"items": [dict(row) for row in rows], "total": len(rows)}

    @app.patch("/api/v2/admin/tickets/{ticket_id}")
    def admin_update_ticket(ticket_id: str, body: AdminTicketPatch,
                            user: sqlite3.Row = Depends(admin_user)):
        data = body.model_dump(exclude_unset=True)
        if not data:
            return error("VALIDATION_ERROR", "Güncellenecek alan gönderilmedi.", 422)
        data["updated_at"] = iso(now())
        columns = ", ".join(f"{key} = ?" for key in data)
        with closing(db.connect()) as conn, conn:
            cursor = conn.execute(f"UPDATE support_tickets SET {columns} WHERE id = ?",
                                  list(data.values()) + [ticket_id])
            if cursor.rowcount == 0:
                raise HTTPException(status_code=404, detail="NOT_FOUND")
            row = conn.execute("SELECT * FROM support_tickets WHERE id = ?", (ticket_id,)).fetchone()
        return dict(row)

    @app.post("/api/v2/admin/notifications", status_code=201)
    def admin_notify(body: AdminNotifyBody, user: sqlite3.Row = Depends(admin_user)):
        if body.target_type != "all" and not body.target_value:
            return error("TARGET_REQUIRED", "Segment veya kullanıcı hedefi gerekli.", 422)
        with closing(db.connect()) as conn, conn:
            recipients = recipient_rows(conn, body.target_type, body.target_value)
            stamp = iso(now())
            scope = "all" if body.target_type == "all" else (
                "user" if body.target_type == "user" else "segment")
            for recipient in recipients:
                conn.execute(
                    "INSERT INTO notifications (id, user_id, created_by_admin_id, title, body, "
                    "priority, action_url, expires_at, target_scope, created_at) "
                    "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                    (f"ntf_{uuid.uuid4()}", recipient["id"], user["id"], body.title, body.body,
                     body.priority, body.link_url, body.expires_at, scope, stamp),
                )
        return {"recipient_count": len(recipients), "priority": body.priority}

    @app.post("/api/v2/admin/emails/send")
    def admin_send_email(body: AdminEmailBody, user: sqlite3.Row = Depends(admin_user)):
        if body.target_type != "all" and not body.target_value:
            return error("TARGET_REQUIRED", "Segment veya kullanıcı hedefi gerekli.", 422)
        if "\r" in body.subject or "\n" in body.subject:
            return error("INVALID_HEADER", "Konu alanında satır sonu kullanılamaz.", 422)
        safe_html = sanitize_html(body.body_html)
        sent = 0
        failed = 0
        skipped = 0
        with closing(db.connect()) as conn, conn:
            recipients = recipient_rows(conn, body.target_type, body.target_value)
            for recipient in recipients:
                if not recipient["email_marketing_opt_in"]:
                    skipped += 1
                    continue
                result = mailer.send(
                    conn, "admin_custom", recipient["email"], user_id=recipient["id"],
                    sent_by_admin_id=user["id"], subject=body.subject,
                    body_html=safe_html, body_text=body.body_text)
                if result.status == "failed":
                    failed += 1
                else:
                    sent += 1
        return {"template_key": "admin_custom", "sent_count": sent,
                "failed_count": failed, "skipped_opt_out": skipped}

    @app.get("/api/v2/admin/logs/emails")
    def admin_logs(template_key: str | None = None, status: str | None = None,
                   limit: int = 50, user: sqlite3.Row = Depends(admin_user)):
        clauses = []
        values: list[Any] = []
        if template_key:
            clauses.append("template_name = ?")
            values.append(template_key)
        if status:
            clauses.append("status = ?")
            values.append(status)
        where = f"WHERE {' AND '.join(clauses)}" if clauses else ""
        limit = max(1, min(limit, 200))
        with closing(db.connect()) as conn:
            rows = conn.execute(f"SELECT * FROM email_logs {where} ORDER BY created_at DESC "
                                f"LIMIT {limit}", values).fetchall()
        return {"items": [dict(row) for row in rows], "total": len(rows)}

    if FRONTEND_DIR.exists():
        app.mount("/", StaticFiles(directory=str(FRONTEND_DIR), html=True), name="frontend")

    return app


app = create_app()
