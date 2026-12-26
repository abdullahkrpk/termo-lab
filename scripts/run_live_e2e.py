#!/usr/bin/env python3
"""V2 tam 5 gruplu canli E2E dogrulama betigi (gecici DB + canli Uvicorn + Chromium).

Canli `v2/db/isi_kaybi_v2.db` dosyasina ve `:8082` surecine DOKUNMAZ.
Yalniz kendi gecici klasorunde taze v3 SQLite DB ve bos yerel port uzerinde calisir,
bitince sunucuyu kapatir, gecici klasoru siler ve canli DB'de test verisi
olmadigini salt okunur sorguyla dogrular.
"""
from __future__ import annotations

import os
import shutil
import socket
import sqlite3
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path

import httpx
from playwright.sync_api import sync_playwright

V2_DIR = Path(__file__).resolve().parents[1]
REPO_ROOT = V2_DIR.parent
LIVE_DB = V2_DIR / "db" / "isi_kaybi_v2.db"
if str(REPO_ROOT) not in sys.path:
    sys.path.insert(0, str(REPO_ROOT))


def free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


def paste_otp(page, code: str) -> tuple[str, int]:
    page.evaluate(
        """(code) => {
            const box = document.querySelector('.otp-box');
            const dt = new DataTransfer();
            dt.setData('text/plain', code);
            box.dispatchEvent(new ClipboardEvent('paste', {
                clipboardData: dt, bubbles: true, cancelable: true
            }));
        }""",
        code,
    )
    vals = page.evaluate(
        "Array.from(document.querySelectorAll('.otp-box')).map(b => b.value).join('')"
    )
    focus_idx = page.evaluate(
        "Array.from(document.querySelectorAll('.otp-box')).indexOf(document.activeElement)"
    )
    return vals, int(focus_idx)


def main() -> int:
    run_tag = uuid.uuid4().hex[:6]
    prefix = f"e2e_3c_{run_tag}"
    tmp_dir = Path(tempfile.mkdtemp(prefix=f"isi_v2_{run_tag}_"))
    tmp_db = tmp_dir / "e2e_v2.db"
    port = free_port()
    base = f"http://127.0.0.1:{port}"
    api_base = f"{base}/api/v2"

    env = os.environ.copy()
    env["ENV"] = "development"
    env["IK_DEV_OTP"] = "1"
    env["ISI_DB_PATH"] = str(tmp_db)
    env["IK_DB_PATH"] = str(tmp_db)
    env["PYTHONPATH"] = str(REPO_ROOT)

    # On Windows, piping stdout/stderr without draining deadlocks after ~4 KB.
    proc = subprocess.Popen(
        [
            sys.executable, "-m", "uvicorn", "v2.backend.app:app",
            "--host", "127.0.0.1", "--port", str(port), "--log-level", "warning",
        ],
        env=env,
        cwd=str(REPO_ROOT),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )

    checks: list[tuple[str, bool, str]] = []

    def check(name: str, cond: bool, detail: str = "") -> None:
        checks.append((name, bool(cond), detail))
        status = "PASS" if cond else "FAIL"
        print(f"[{status}] {name}: {detail}", flush=True)

    try:
        for _ in range(60):
            try:
                if httpx.get(f"{api_base}/auth/me", timeout=2.0).status_code == 401:
                    break
            except Exception:
                pass
            time.sleep(0.2)
        else:
            raise RuntimeError(f"Uvicorn {port} portunda baslatilamadi")

        client = httpx.Client(base_url=base, timeout=20.0)

        # ------------------------------------------------------------------
        # GRUP 1: OTP 5 yanlis deneme, 60 sn soguma & Rate-Limit
        # ------------------------------------------------------------------
        g1_email = f"{prefix}_g1@example.com"
        reg = client.post("/api/v2/auth/register", json={
            "email": g1_email, "password": "Password123!",
            "terms_accepted": True, "terms_version": "v1.0-2026-12",
            "email_marketing_opt_in": True,
        })
        real_otp = reg.json().get("dev_otp", "")
        check("G1 register", reg.status_code == 201 and len(real_otp) == 6,
              f"status={reg.status_code}")

        wrong_otp = "000000" if real_otp != "000000" else "111111"
        rems = []
        for _ in range(4):
            res = client.post("/api/v2/auth/verify-email",
                              json={"email": g1_email, "code": wrong_otp})
            rem = (res.json().get("error") or {}).get("details", {}).get("remaining_attempts")
            rems.append((res.status_code, rem))
        check("G1 4 wrong attempts 4->1",
              rems == [(422, 4), (422, 3), (422, 2), (422, 1)], str(rems))

        w5 = client.post("/api/v2/auth/verify-email",
                         json={"email": g1_email, "code": wrong_otp})
        with sqlite3.connect(tmp_db) as con:
            inv_at, att_cnt = con.execute(
                "SELECT invalidated_at, attempt_count FROM otp_codes ORDER BY created_at DESC LIMIT 1"
            ).fetchone()
        check("G1 5th wrong invalidates OTP",
              w5.status_code == 422 and inv_at is not None and att_cnt == 5,
              f"status={w5.status_code} inv={inv_at} att={att_cnt}")

        w6 = client.post("/api/v2/auth/verify-email",
                         json={"email": g1_email, "code": real_otp})
        check("G1 6th real OTP rejected", w6.status_code == 422, f"status={w6.status_code}")

        resend = client.post("/api/v2/auth/resend-code",
                             json={"email": g1_email, "purpose": "register_verify"})
        ra_hdr = resend.headers.get("retry-after")
        ra_body = (resend.json().get("error") or {}).get("details", {}).get("retry_after_seconds")
        check(
            "G1 resend 429 + Retry-After",
            resend.status_code == 429 and ra_hdr is not None and isinstance(ra_body, int)
            and 1 <= ra_body <= 60 and int(ra_hdr) == ra_body,
            f"status={resend.status_code} hdr={ra_hdr} body={ra_body}",
        )

        # login_limiter: 8 wrong passwords -> 401, 9th -> 429 + Retry-After: 300
        rl_email = f"{prefix}_rl@example.com"
        login_res = []
        for _ in range(9):
            lr = client.post("/api/v2/auth/login",
                             json={"email": rl_email, "password": "WrongPassword!"})
            login_res.append((lr.status_code, lr.headers.get("retry-after")))
        check(
            "G1 login_limiter 9th 429 + Retry-After",
            [s for s, _ in login_res[:8]] == [401] * 8
            and login_res[8][0] == 429 and login_res[8][1] == "300",
            str(login_res),
        )

        # otp_limiter: >20 verify attempts for g1_email -> 429 + Retry-After: 600
        otp_rl = None
        for idx in range(25):
            vr = client.post("/api/v2/auth/verify-email",
                             json={"email": g1_email, "code": "999999"})
            if vr.status_code == 429:
                otp_rl = (idx + 1, vr.status_code, vr.headers.get("retry-after"),
                          (vr.json().get("error") or {}).get("code"))
                break
        check("G1 otp_limiter 429 + Retry-After",
              otp_rl is not None and otp_rl[1] == 429 and otp_rl[2] == "600",
              str(otp_rl))

        # ------------------------------------------------------------------
        # PLAYWRIGHT CHROMIUM (G2, G3, G4, G5 + G1 wrong attempt UI check)
        # ------------------------------------------------------------------
        with sync_playwright() as p:
            browser = p.chromium.launch(headless=True)
            console_errors: list[str] = []
            csp_violations: list[str] = []

            def attach_listeners(pg) -> None:
                pg.on("console", lambda m: console_errors.append(m.text)
                      if m.type == "error"
                      and "401" not in m.text
                      and "503" not in m.text
                      and "422" not in m.text else None)
                pg.on("pageerror", lambda e: console_errors.append(f"PAGEERROR: {e}"))
                pg.evaluate(
                    "document.addEventListener('securitypolicyviolation', "
                    "e => window.__cspHits = (window.__cspHits || 0) + 1)"
                )

            # Register user u2 (unverified, opt_in=False) and user u_del (for delete test)
            u2_email = f"{prefix}_u2@example.com"
            r_u2 = client.post("/api/v2/auth/register", json={
                "email": u2_email, "password": "OldPassword123!",
                "terms_accepted": True, "terms_version": "v1.0-2026-12",
                "email_marketing_opt_in": False,
            })
            u2_otp = r_u2.json()["dev_otp"]

            # G1+G2+G3 in Chromium context 1
            ctx1 = browser.new_context(viewport={"width": 390, "height": 844})
            p1 = ctx1.new_page()
            p1.goto(base, wait_until="networkidle")
            attach_listeners(p1)

            # G3 Google OAuth 503 UI check
            g503_api = client.get("/api/v2/auth/google/start")
            check("G3 Google API 503",
                  g503_api.status_code == 503
                  and g503_api.json()["error"]["code"] == "GOOGLE_OAUTH_NOT_CONFIGURED",
                  f"status={g503_api.status_code}")
            p1.locator("button:has-text('Google ile Devam Et')").click()
            p1.wait_for_selector(".otp-info:not([hidden])", timeout=5000)
            g_msg = p1.locator(".otp-info").inner_text()
            check("G3 Google 503 Chromium message", "yapılandırılmamış" in g_msg, g_msg)

            # G2 Unverified login -> verify_email + wrong OTP UI remaining_attempts check
            p1.fill("#email", u2_email)
            p1.fill("#password", "OldPassword123!")
            p1.click("button[type='submit']")
            p1.wait_for_selector("text=E-postanı doğrula", timeout=5000)
            check("G2 unverified login -> verify_email", True, "verify screen visible")

            # Send 1 wrong OTP via UI and check "Kalan deneme hakkı: 4" renders
            wrong2 = "000000" if u2_otp != "000000" else "111111"
            paste_otp(p1, wrong2)
            p1.click("button[type='submit']")
            p1.wait_for_selector("text=Kalan deneme hakkı: 4", timeout=5000)
            check("G1 UI wrong OTP shows remaining_attempts=4", True, "rendered")

            # Paste real OTP into 6 boxes via ClipboardEvent -> verify -> Onboarding
            vals, focus_idx = paste_otp(p1, u2_otp)
            check("G2 OTP 6-box paste + autofocus",
                  vals == u2_otp and focus_idx == 5, f"vals={vals} focus={focus_idx}")
            p1.click("button[type='submit']")
            p1.wait_for_selector("text=Profilini tamamla", timeout=5000)

            p1.fill("#fullName", "Ayşe Demir")
            p1.click("button:has-text('Ticari')")
            p1.click("button:has-text('Makina Mühendisi')")
            p1.click("button[type='submit']")
            p1.wait_for_selector("text=Yeni Hesap Başlat", timeout=5000)
            check("G2 Onboarding -> empty Home", True, "empty state shown")

            old_cookie_val = {ck["name"]: ck["value"] for ck in ctx1.cookies()}["ik_session"]

            # G2 Forgot password full Chromium UI chain (in ctx2 so ctx1 session stays testable)
            ctx2 = browser.new_context(viewport={"width": 390, "height": 844})
            p2 = ctx2.new_page()
            p2.goto(base, wait_until="networkidle")
            attach_listeners(p2)
            p2.click("button:has-text('Şifremi unuttum')")
            p2.wait_for_selector("text=Şifre sıfırlama", timeout=5000)
            p2.fill("#email", u2_email)
            p2.click("button[type='submit']")
            p2.wait_for_selector("text=Sıfırlama kodunu gir", timeout=5000)
            f_otp = p2.locator(".dev-band b").inner_text().strip()
            f_vals, f_focus = paste_otp(p2, f_otp)
            check("G2 forgot OTP 6-box paste", f_vals == f_otp and f_focus == 5, f"vals={f_vals}")
            p2.click("button[type='submit']")
            p2.wait_for_selector("text=Yeni şifre oluştur", timeout=5000)
            p2.fill("#resetPassword", "NewPassword123!")
            p2.fill("#resetPassword2", "NewPassword123!")
            p2.click("button[type='submit']")
            p2.wait_for_selector("#authRoot button:has-text('Giriş yap')", timeout=5000)
            check("G2 reset-password closes to Login", True, "on login screen")

            old_chk = httpx.get(f"{api_base}/auth/me", cookies={"ik_session": old_cookie_val})
            check("G2 old session revoked 401", old_chk.status_code == 401, f"status={old_chk.status_code}")

            # Replay check on a fresh API forgot-password flow
            client.post("/api/v2/auth/forgot-password", json={"email": f"{prefix}_test@example.com"})
            # Register dedicated replay user for clean token-replay check (avoids cooldown on u2)
            rep_email = f"{prefix}_rep@example.com"
            rr = client.post("/api/v2/auth/register", json={
                "email": rep_email, "password": "Password123!",
                "terms_accepted": True, "terms_version": "v1.0-2026-12",
            })
            client.post("/api/v2/auth/verify-email", json={"email": rep_email, "code": rr.json()["dev_otp"]})
            fp_rep = client.post("/api/v2/auth/forgot-password", json={"email": rep_email})
            fv_rep = client.post("/api/v2/auth/forgot-password/verify-code",
                                 json={"email": rep_email, "code": fp_rep.json()["dev_otp"]})
            rtok = fv_rep.json()["reset_token"]
            rs1 = client.post("/api/v2/auth/reset-password",
                              json={"reset_token": rtok, "new_password": "Password456!"})
            rs2 = client.post("/api/v2/auth/reset-password",
                              json={"reset_token": rtok, "new_password": "Password789!"})
            check("G2 reset_token replay 422 OTP_INVALID",
                  rs1.status_code == 200 and rs2.status_code == 422
                  and rs2.json()["error"]["code"] == "OTP_INVALID",
                  f"rs1={rs1.status_code} rs2={rs2.status_code}")

            # Login on p2 with new password -> mandatory Login OTP -> Home
            p2.fill("#email", u2_email)
            p2.fill("#password", "NewPassword123!")
            p2.click("button[type='submit']")
            p2.wait_for_selector("text=Giriş kodunu gir", timeout=5000)
            l_otp = p2.locator(".dev-band b").inner_text().strip()
            paste_otp(p2, l_otp)
            p2.click("button[type='submit']")
            p2.wait_for_selector("text=Yeni Hesap Başlat", timeout=5000)
            check("G2 new password + Login OTP -> Home", True, "logged in")
            u2_cookie = {ck["name"]: ck["value"] for ck in ctx2.cookies()}["ik_session"]

            # ------------------------------------------------------------------
            # GRUP 3: Admin RBAC + Notifications + Critical Banner + Email + Support + 5 Templates
            # ------------------------------------------------------------------
            # Normal user admin check (API 403 + UI hidden)
            norm_adm = httpx.get(f"{api_base}/admin/tickets", cookies={"ik_session": u2_cookie})
            check("G3 normal user /admin/tickets 403", norm_adm.status_code == 403, f"status={norm_adm.status_code}")
            p2.locator("button.avatar").click()
            p2.wait_for_selector("text=Kişisel Bilgiler", timeout=5000)
            check("G3 normal user hides Kontrol Paneli",
                  p2.locator("text=Kontrol Paneli").count() == 0, "hidden")

            # Create admin user via API + promote in temp DB
            adm_email = f"{prefix}_adm@example.com"
            ra = client.post("/api/v2/auth/register", json={
                "email": adm_email, "password": "AdminPassword123!",
                "terms_accepted": True, "terms_version": "v1.0-2026-12",
                "email_marketing_opt_in": True,
            })
            client.post("/api/v2/auth/verify-email", json={"email": adm_email, "code": ra.json()["dev_otp"]})
            client.put("/api/v2/profile", json={
                "full_name": "Admin Kullanıcı", "usage_type": "Ticari",
                "profession_group": "Makina Mühendisi",
            })
            with sqlite3.connect(tmp_db) as con:
                con.execute("UPDATE users SET role = 'admin' WHERE email = ?", (adm_email,))
                con.commit()
            adm_cookie = client.cookies.get("ik_session")

            # Admin Chromium panel visibility & 4 tabs
            ctx_adm = browser.new_context(viewport={"width": 1280, "height": 800})
            ctx_adm.add_cookies([{"name": "ik_session", "value": adm_cookie, "url": base}])
            pa = ctx_adm.new_page()
            pa.goto(base, wait_until="networkidle")
            attach_listeners(pa)
            pa.locator("button.avatar").click()
            pa.wait_for_selector("text=Kontrol Paneli", timeout=5000)
            pa.click("text=Kontrol Paneli")
            pa.wait_for_selector(".admin-tabs", timeout=5000)
            tabs_txt = pa.locator(".admin-tabs").inner_text()
            check("G3 admin panel + 4 tabs in Chromium",
                  all(t in tabs_txt for t in ["Bildirim Gönder", "Özel E-posta", "Destek Talepleri", "Gönderim Logları"]),
                  tabs_txt.replace("\n", " | "))

            # Admin sends normal (segment + user) + critical_banner via UI & API
            n_seg = client.post("/api/v2/admin/notifications", json={
                "target_type": "usage_type", "target_value": "Ticari",
                "title": "Ticari Segment Duyurusu", "body": "Segment bildirimi", "priority": "normal",
            })
            n_usr = client.post("/api/v2/admin/notifications", json={
                "target_type": "user", "target_value": u2_email,
                "title": "Kişisel Bildirim", "body": "Tek kullanıcıya özel", "priority": "normal",
            })
            n_crit = client.post("/api/v2/admin/notifications", json={
                "target_type": "all", "title": "Kritik Bakım Banner",
                "body": "Sistem bakımı planlandı.", "priority": "critical_banner",
            })
            check("G3 admin notifications (segment/user/critical)",
                  n_seg.status_code == 201 and n_usr.status_code == 201 and n_crit.status_code == 201,
                  f"{n_seg.status_code}/{n_usr.status_code}/{n_crit.status_code}")

            p2.reload(wait_until="networkidle")
            banner_dom = p2.locator("#criticalBanner .critical-banner").inner_text(timeout=5000)
            check("G3 critical banner visible in normal user DOM",
                  "Kritik Bakım Banner" in banner_dom, banner_dom)

            # Admin custom email: opt-in vs opt-out + CRLF 422 + sanitizer
            crlf = client.post("/api/v2/admin/emails/send", json={
                "target_type": "all", "subject": "Bad\r\nBcc: evil@example.com", "body_html": "<p>x</p>",
            })
            check("G3 CRLF subject 422 INVALID_HEADER",
                  crlf.status_code == 422 and crlf.json()["error"]["code"] == "INVALID_HEADER",
                  f"status={crlf.status_code}")

            em = client.post("/api/v2/admin/emails/send", json={
                "target_type": "all",
                "subject": "V2 Bakım Bülteni",
                "body_html": "<p onclick='alert(1)'>Merhaba</p><script>alert(2)</script><a href='javascript:alert(3)'>link</a>",
            })
            check("G3 admin_custom opt-in sent & opt-out skipped",
                  em.status_code == 200 and em.json()["sent_count"] >= 1 and em.json()["skipped_opt_out"] >= 1,
                  str(em.json()))

            # Check sanitizer via isolated subprocess using the same dev env and check 5 templates in temp DB email_logs
            cleaned = subprocess.check_output(
                [
                    sys.executable, "-c",
                    "from v2.backend.app import sanitize_html; "
                    "print(sanitize_html(\"<p onclick='alert(1)'>X</p><script>bad()</script>"
                    "<a href='javascript:evil()'>A</a>\"))",
                ],
                env=env, cwd=str(REPO_ROOT), text=True,
            ).strip()
            check("G3 sanitize_html strips script/on*/javascript:",
                  "<script" not in cleaned and "onclick=" not in cleaned and "javascript:" not in cleaned.lower(),
                  cleaned)

            with sqlite3.connect(tmp_db) as con:
                tpls = {row[0] for row in con.execute("SELECT DISTINCT template_name FROM email_logs").fetchall()}
            expected_tpls = {"register_verify", "login_otp", "password_reset", "welcome", "admin_custom"}
            check("G3 email_logs contains all 5 templates",
                  expected_tpls.issubset(tpls), str(sorted(tpls)))

            # ------------------------------------------------------------------
            # GRUP 4: Profile 3 fields, Theme persistence, Guide+Support, Logout-all, Change-PW, Logout, Delete
            # ------------------------------------------------------------------
            # Profile personal info edit + reload persistence
            p2.locator("button.avatar").click()
            p2.wait_for_selector("text=Kişisel Bilgiler", timeout=5000)
            p2.click("text=Kişisel Bilgiler")
            p2.wait_for_selector("#piName", timeout=5000)
            p2.fill("#piName", "Ayşe Güncel")
            p2.click("button:has-text('Bireysel')")
            p2.select_option("#piProfession", "Mimar / İnşaat")
            p2.click("button[type='submit']")
            p2.wait_for_selector("text=Kişisel Bilgiler", timeout=5000)
            p2.reload(wait_until="networkidle")
            p2.locator("button.avatar").click()
            p2.wait_for_selector("text=Ayşe Güncel", timeout=5000)
            prof_txt = p2.locator("#view").inner_text()
            check("G4 Profile 3-field edit persisted across reload",
                  "Ayşe Güncel" in prof_txt and "Bireysel" in prof_txt and "Mimar / İnşaat" in prof_txt,
                  "Ayşe Güncel · Bireysel · Mimar / İnşaat")

            # Settings: Light / Dark / System theme + Dark persists across reload + preferences + security note
            p2.click("text=Ayarlar")
            p2.wait_for_selector("button:has-text('Koyu')", timeout=5000)
            check("G4 security mail notice visible",
                  p2.locator("text=Güvenlik ve doğrulama mailleri kapatılamaz").count() > 0, "visible")
            p2.click("button:has-text('Açık')")
            p2.wait_for_timeout(250)
            t_light = p2.evaluate("document.documentElement.getAttribute('data-theme')")
            p2.click("button:has-text('Sistem')")
            p2.wait_for_timeout(250)
            p2.click("button:has-text('Koyu')")
            p2.wait_for_timeout(400)
            t_dark = p2.evaluate("document.documentElement.getAttribute('data-theme')")
            p2.reload(wait_until="networkidle")
            t_after = p2.evaluate("document.documentElement.getAttribute('data-theme')")
            check("G4 Light/System/Dark theme + reload persistence",
                  t_light == "light" and t_dark == "dark" and t_after == "dark",
                  f"light={t_light} dark={t_dark} after={t_after}")

            # Guide & Support in Chromium UI + Admin ticket resolution
            p2.locator("button.avatar").click()
            p2.wait_for_selector("text=Rehber & Destek", timeout=5000)
            p2.click("text=Rehber & Destek")
            p2.wait_for_selector("#ticketSubject", timeout=5000)
            guide_ok = "TS 825" in p2.locator("#view").inner_text()
            p2.fill("#ticketSubject", "E2E Canlı Destek Talebi")
            p2.fill("#ticketMessage", "Otomatik tarayıcı üzerinden gönderilen destek talebi.")
            p2.click("button:has-text('Gönder')")
            p2.wait_for_timeout(400)
            tkts = client.get("/api/v2/admin/tickets").json()["items"]
            target_tkt = next((t for t in tkts if t["subject"] == "E2E Canlı Destek Talebi"), None)
            upd = client.patch(f"/api/v2/admin/tickets/{target_tkt['id']}", json={
                "status": "resolved", "admin_note": "Çözüldü E2E",
            }) if target_tkt else None
            check("G4+G3 Guide visible + Support ticket -> Admin resolved",
                  guide_ok and upd is not None and upd.status_code == 200 and upd.json()["status"] == "resolved",
                  f"guide={guide_ok} ticket={target_tkt['id'] if target_tkt else None}")

            # Toggle notification/marketing prefs via API + verify persisted
            pref = httpx.patch(f"{api_base}/profile/preferences",
                               cookies={"ik_session": u2_cookie},
                               json={"email_marketing_opt_in": True, "in_app_notifications_enabled": True})
            check("G4 notification & marketing preferences PATCH",
                  pref.status_code == 200 and pref.json()["email_marketing_opt_in"] is True,
                  f"status={pref.status_code}")

            # Change password + logout-all check
            # (Keep u2 logged in for G5, test change-pw + logout-all + logout + delete on dedicated user u_prof)
            uprof_email = f"{prefix}_prof@example.com"
            rp = client.post("/api/v2/auth/register", json={
                "email": uprof_email, "password": "Password123!",
                "terms_accepted": True, "terms_version": "v1.0-2026-12",
            })
            c_prof = httpx.Client(base_url=base, timeout=15.0)
            c_prof.post("/api/v2/auth/verify-email", json={"email": uprof_email, "code": rp.json()["dev_otp"]})
            c_prof.put("/api/v2/profile", json={
                "full_name": "Profil Test", "usage_type": "Bireysel", "profession_group": "Diğer",
            })
            prof_sess_1 = c_prof.cookies.get("ik_session")
            chpw = c_prof.post("/api/v2/profile/change-password", json={
                "current_password": "Password123!", "new_password": "Password456!",
            })
            old_prof_chk = httpx.get(f"{api_base}/auth/me", cookies={"ik_session": prof_sess_1})
            check("G4 change-password revokes session 401",
                  chpw.status_code == 200 and old_prof_chk.status_code == 401,
                  f"chpw={chpw.status_code} old={old_prof_chk.status_code}")

            # Login again with new password + Login OTP, test logout-all and UI Hesabı Sil
            lp2 = c_prof.post("/api/v2/auth/login", json={"email": uprof_email, "password": "Password456!"})
            c_prof.post("/api/v2/auth/login/verify-otp", json={
                "challenge_token": lp2.json()["challenge_token"], "code": lp2.json()["dev_otp"],
            })
            sess_a = c_prof.cookies.get("ik_session")
            la = c_prof.post("/api/v2/auth/logout-all")
            la_chk = httpx.get(f"{api_base}/auth/me", cookies={"ik_session": sess_a})
            check("G4 logout-all revokes sessions 401",
                  la.status_code == 200 and la_chk.status_code == 401,
                  f"la={la.status_code} old={la_chk.status_code}")

            # Fresh login for u_prof in Chromium -> Hesabı Sil UI flow
            time.sleep(0.1)
            with sqlite3.connect(tmp_db) as con:
                # Avoid 60s login_otp resend wait only by waiting or checking if new OTP issues (different purpose/time)
                pass
            # Use dedicated fresh user u_del for Hesabı Sil UI so no login_otp 60s wait needed
            udel_email = f"{prefix}_del@example.com"
            r_del = client.post("/api/v2/auth/register", json={
                "email": udel_email, "password": "DeletePass123!",
                "terms_accepted": True, "terms_version": "v1.0-2026-12",
            })
            c_del = httpx.Client(base_url=base, timeout=15.0)
            c_del.post("/api/v2/auth/verify-email", json={"email": udel_email, "code": r_del.json()["dev_otp"]})
            c_del.put("/api/v2/profile", json={
                "full_name": "Silinecek Kullanıcı", "usage_type": "Bireysel", "profession_group": "Diğer",
            })
            del_cookie = c_del.cookies.get("ik_session")
            with sqlite3.connect(tmp_db) as con:
                del_uid = con.execute("SELECT id FROM users WHERE email = ?", (udel_email,)).fetchone()[0]
                del_log_count = con.execute("SELECT COUNT(*) FROM email_logs WHERE user_id = ?", (del_uid,)).fetchone()[0]

            ctx_del = browser.new_context(viewport={"width": 390, "height": 844})
            ctx_del.add_cookies([{"name": "ik_session", "value": del_cookie, "url": base}])
            p_del = ctx_del.new_page()
            p_del.goto(base, wait_until="networkidle")
            p_del.locator("button.avatar").click()
            p_del.wait_for_selector("text=Ayarlar", timeout=5000)
            p_del.click("text=Ayarlar")
            p_del.wait_for_selector("button:has-text('Hesabımı sil')", timeout=5000)
            p_del.click("button:has-text('Hesabımı sil')")
            p_del.wait_for_selector("#delPhrase", timeout=5000)
            p_del.fill("#delPhrase", "HESABIMI SIL")
            p_del.fill("#delPassword", "DeletePass123!")
            p_del.click("button:has-text('Hesabı sil')")
            p_del.wait_for_selector("#authRoot button:has-text('Giriş yap')", timeout=5000)

            del_me = httpx.get(f"{api_base}/auth/me", cookies={"ik_session": del_cookie})
            with sqlite3.connect(tmp_db) as con:
                u_rem = con.execute("SELECT COUNT(*) FROM users WHERE id = ?", (del_uid,)).fetchone()[0]
                s_rem = con.execute("SELECT COUNT(*) FROM sessions WHERE user_id = ?", (del_uid,)).fetchone()[0]
                anon_rows = con.execute(
                    "SELECT user_id, recipient_email FROM email_logs WHERE recipient_email LIKE 'deleted_%@silindi.invalid'"
                ).fetchall()
            check("G4 Hesabı Sil CASCADE + email_logs anonymization + 401",
                  del_me.status_code == 401 and u_rem == 0 and s_rem == 0 and len(anon_rows) >= del_log_count > 0
                  and all(uid is None for uid, _ in anon_rows),
                  f"me={del_me.status_code} u={u_rem} s={s_rem} anon={len(anon_rows)}")
            ctx_del.close()

            # ------------------------------------------------------------------
            # GRUP 5: Notification Center, Project Lifecycle, 8 Tools UI, Mobile/Desktop Overflow
            # ------------------------------------------------------------------
            # Notification center: read 1 -> unread drops, read-all -> 0
            p2.locator("button[data-focus-id='notifications']").click()
            p2.wait_for_selector(".notif-item", timeout=5000)
            n_before = httpx.get(f"{api_base}/notifications", cookies={"ik_session": u2_cookie}).json()["unread_count"]
            p2.locator(".notif-item button:has-text('Okundu işaretle')").first.click()
            p2.wait_for_timeout(300)
            n_mid = httpx.get(f"{api_base}/notifications", cookies={"ik_session": u2_cookie}).json()["unread_count"]
            p2.click("button:has-text('Tümünü okundu')")
            p2.wait_for_timeout(300)
            n_after = httpx.get(f"{api_base}/notifications", cookies={"ik_session": u2_cookie}).json()["unread_count"]
            p2.locator(".sheet-close, button[aria-label='Kapat']").first.click()
            check("G5 Notification Center single read + read-all",
                  n_before >= 2 and n_mid == n_before - 1 and n_after == 0,
                  f"before={n_before} mid={n_mid} after={n_after}")

            # 8 Quick Tools in real Chromium UI
            tool_labels = [
                ("radiator", "Radyatör"),
                ("pipe", "Boru çapı"),
                ("pressure-pump", "Basınç"),
                ("ufh", "Yerden ısıtma"),
                ("heat-pump", "Isı pompası"),
                ("natural-gas", "Doğalgaz"),
                ("boiler", "Kazan"),
                ("u-value", "U değeri"),
            ]
            for key, lbl in tool_labels:
                p2.locator("button[data-nav='tools']").click()
                p2.wait_for_selector("text=Hızlı mühendislik araçları", timeout=5000)
                p2.locator(f"#view button:has-text('{lbl}')").first.click()
                p2.wait_for_selector("button:has-text('Hesapla')", timeout=5000)
                p2.click("button:has-text('Hesapla')")
                p2.wait_for_selector(".result-box .rval", timeout=5000)
                txt = p2.locator(".result-box").inner_text().replace("\n", " | ")
                bad = ("NaN" in txt) or ("— L/h" in txt) or (not txt.strip())
                if key == "pipe":
                    bad = bad or ("L/h" not in txt)
                check(f"G5 Chromium UI tool {key}", not bad, txt[:115])

            # Project lifecycle: Bozcaada .flag-panel -> room -> Rust calc -> Step 2/3 -> Detail -> Report -> Search/Duplicate/Delete
            p2.locator("button[data-nav='home']").click()
            p2.wait_for_selector("button:has-text('Yeni Hesap Başlat')", timeout=5000)
            p2.click("button:has-text('Yeni Hesap Başlat')")
            p2.wait_for_selector("#projectName", timeout=5000)
            p2.fill("#projectName", "Bozcaada Konut")
            p2.click("button.loc-btn")
            p2.wait_for_selector("input.search-input", timeout=5000)
            p2.fill("input.search-input", "Bozcaada")
            p2.wait_for_timeout(300)
            p2.locator("button.zrow:has-text('Bozcaada')").first.click()
            p2.wait_for_selector(".flag-panel", timeout=5000)
            p2.click(".flag-panel button:has-text('Önerilen değeri kullan')")
            p2.wait_for_selector(".fp-save", timeout=5000)
            fp_save = p2.locator(".fp-save").inner_text()
            check("G5 Bozcaada flag-panel approval", "Rüzgarlı" in fp_save and "3,0" in fp_save, fp_save)
            p2.click("button:has-text('Devam et')")
            p2.wait_for_selector("text=Mahal ve yapı elemanları", timeout=5000)
            p2.click("button:has-text('Mahal ekle ve hesapla')")
            p2.wait_for_selector("text=Eklenen mahaller", timeout=5000)

            strip = p2.locator(".sticky-summary").inner_text().replace("\n", " | ")
            check("G5 Step 2 sticky-summary nonzero kW",
                  "0,00 kW" not in strip and "kW" in strip, strip)

            p2.click("button:has-text('Sonuçlara geç')")
            p2.wait_for_selector("text=Sonuç ve rapor", timeout=5000)
            step3 = p2.locator("#view").inner_text()
            check("G5 Step 3 nonzero total + EN 442 BOM",
                  "Toplam ısı kaybı\n0\nW" not in step3 and "Radyatör vanası" in step3 and "Duvar konsolu" in step3,
                  " ".join(step3.splitlines()[:18]))

            p2.click("button:has-text('Projelerime dön')")
            p2.wait_for_selector("button.prow-open:has-text('Bozcaada Konut')", timeout=5000)

            # Check DB windy_region=1 + auto-save rename PATCH + Detail latest_snapshot + HTML report
            projs = httpx.get(f"{api_base}/projects", cookies={"ik_session": u2_cookie}).json()["items"]
            boz = projs[0]
            check("G5 Bozcaada windy_region saved in DB", bool(boz["windy_region"]) is True, f"windy={boz['windy_region']}")
            patch_res = httpx.patch(f"{api_base}/projects/{boz['id']}",
                                    cookies={"ik_session": u2_cookie},
                                    json={"name": "Bozcaada Konut Güncel"})
            check("G5 auto-save PATCH name", patch_res.status_code == 200, f"status={patch_res.status_code}")

            rep_res = httpx.get(f"{api_base}/projects/{boz['id']}/report", cookies={"ik_session": u2_cookie})
            check("G5 HTML report nonzero + disclaimer",
                  rep_res.status_code == 200 and "Ön hesaplama sonucudur" in rep_res.text and "Salon" in rep_res.text,
                  f"status={rep_res.status_code}")

            p2.reload(wait_until="networkidle")
            p2.wait_for_selector("button.prow-open:has-text('Bozcaada Konut Güncel')", timeout=5000)
            p2.locator("button.prow-open:has-text('Bozcaada Konut Güncel')").first.click()
            p2.wait_for_selector("text=Son hesap", timeout=5000)
            detail_txt = p2.locator("#view").inner_text()
            check("G5 Project Detail latest_snapshot valid date",
                  "Son hesap" in detail_txt and "Invalid Date" not in detail_txt,
                  " | ".join([ln for ln in detail_txt.splitlines() if "Son hesap" in ln or "W" in ln][:4]))

            # Back to Projects -> Duplicate -> Search -> Confirmed Delete
            p2.locator("button[data-nav='home']").click()
            p2.wait_for_selector("button[aria-label*='çoğalt']", timeout=5000)
            p2.locator("button[aria-label*='çoğalt']").first.click()
            p2.wait_for_selector("button.prow-open:has-text('(Kopya)')", timeout=5000)
            p2.fill("input.search-input", "Kopya")
            p2.wait_for_timeout(200)
            vis_rows = p2.locator(".prow:not([hidden])").count()
            check("G5 Project duplicate + search filter", vis_rows == 1, f"visible={vis_rows}")

            p2.fill("input.search-input", "")
            p2.wait_for_timeout(200)
            p2.locator(".prow button[aria-label*='sil']").first.click()
            p2.wait_for_selector("text=Silme onayı", timeout=5000)
            p2.locator(".sheet button.btn-danger:has-text('Sil')").click()
            p2.wait_for_timeout(400)
            after_del = httpx.get(f"{api_base}/projects", cookies={"ik_session": u2_cookie}).json()["total"]
            check("G5 Project confirmed delete", after_del == 1, f"remaining={after_del}")

            # Viewport horizontal overflow check (390x844 and 1280x800) + CSP + Console errors
            p2.set_viewport_size({"width": 390, "height": 844})
            p2.wait_for_timeout(150)
            ov_mob = p2.evaluate("document.documentElement.scrollWidth - document.documentElement.clientWidth")
            p2.set_viewport_size({"width": 1280, "height": 800})
            p2.wait_for_timeout(200)
            ov_desk = p2.evaluate("document.documentElement.scrollWidth - document.documentElement.clientWidth")
            check("G5 mobile & desktop overflow 0", ov_mob <= 0 and ov_desk <= 0, f"mob={ov_mob} desk={ov_desk}")

            # G4 Logout UI on p2
            p2.locator("button.avatar").click()
            p2.wait_for_selector("button:has-text('Çıkış Yap')", timeout=5000)
            p2.click("button:has-text('Çıkış Yap')")
            p2.wait_for_selector(".sheet button.btn-danger:has-text('Çıkış yap')", timeout=5000)
            p2.locator(".sheet button.btn-danger:has-text('Çıkış yap')").click()
            p2.wait_for_selector("#authRoot button:has-text('Giriş yap')", timeout=5000)
            check("G4 Logout UI -> Login", True, "returned to login")

            for pg in (p1, p2, pa):
                csp_hits = pg.evaluate("window.__cspHits || 0")
                if csp_hits:
                    csp_violations.append(f"csp={csp_hits}")
            check("G5 CSP violations 0", len(csp_violations) == 0, str(csp_violations))
            check("G5 unexpected console errors 0", len(console_errors) == 0, str(console_errors))

            ctx1.close()
            ctx2.close()
            ctx_adm.close()
            browser.close()

        # Isolation check against live DB (read-only)
        if LIVE_DB.exists():
            with sqlite3.connect(f"file:{LIVE_DB}?mode=ro", uri=True) as live_con:
                leaked = live_con.execute(
                    "SELECT COUNT(*) FROM users WHERE email LIKE ?", (f"{prefix}%",)
                ).fetchone()[0]
            check("Isolation live DB 0 test rows", leaked == 0, f"leaked={leaked}")
        else:
            check("Isolation live DB 0 test rows", True, "live DB absent")

    finally:
        proc.terminate()
        try:
            proc.wait(timeout=5)
        except Exception:
            proc.kill()
        shutil.rmtree(tmp_dir, ignore_errors=True)

    failed = [c for c in checks if not c[1]]
    print(f"\nSUMMARY: {len(checks) - len(failed)}/{len(checks)} PASS", flush=True)
    if failed:
        print("FAILED:", failed, flush=True)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
