#!/usr/bin/env python3
"""V2 web uygulaması sözleşme denetimi (statik).

Gerçek dosyaları okur; hiçbir iddiayı tahmin etmez. Başarısızlıkta exit 1.

Kapsam (SVG 5 aşamalı akış):
  * index.html / styles.css / app.js var, app.js sözdizimi geçerli.
  * Misafir girişi yok; AUTH: Google, KVKK onayı, 6 haneli OTP, Login OTP,
    doğrulanmamış hesap kurtarma, 3 adımlı şifre sıfırlama.
  * ONBOARDING: 3 zorunlu alan, firma/MMO yok.
  * MAIN: üst bar zil+rozet+avatar+kritik banner, boş durum, arama,
    çoğaltma, onaylı silme, flag-panel, auto-save, PDF rapor, bildirim merkezi.
  * PROFILE: 4 bölüm, tema, şifre, oturumlar, bildirim tercihleri, hesap silme.
  * ADMIN_SYS: RBAC + 4 sekme + API yolları.
  * 4 ekran durumu, erişilebilirlik, tokenlar ve dokunma hedefleri.

Kullanım: python v2/scripts/check_web_contract.py
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRONT = ROOT / "v2" / "frontend"
INDEX = FRONT / "index.html"
CSS = FRONT / "styles.css"
JS = FRONT / "app.js"
THEME_INIT = FRONT / "theme-init.js"

DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."
PROFESSIONS = [
    "Makina Mühendisi", "Tesisat Ustası / Tekniker", "Mimar / İnşaat",
    "Firma / Taahhüt", "Öğrenci / Akademik", "Diğer",
]
FLAGGED = ["Kahta", "Bozcaada", "Kuşadası", "Yunak"]
LIGHT_TOKENS = [
    "#F5F6F8", "#FFFFFF", "#EDEFF2", "#E7E9EE", "#DCE0E6", "#C3C9D2",
    "#1A1D23", "#4B515B", "#686F7A", "#5D6470", "#C2410C", "#A83809", "#B03A0A",
    "#B3261E", "#A3221B", "#176B3C", "#1554B5", "#FDF0DC", "#7A4A00",
    "#EBD5AE", "#FCE8E6", "#F2C1BC", "#8A919C", "#7C8490",
]
DARK_TOKENS = [
    "#0F1115", "#171A1F", "#1F232A", "#232830", "#2B3038", "#3C434D",
    "#F0F2F5", "#BCC2CB", "#9BA3AE", "#F46A2E", "#E05A22", "#FF9A66",
    "#1C0B02", "#C0342B", "#FF9C94", "#4CC38A", "#7EB3FF", "#2B2113",
    "#F5C67B", "#4A3A1E", "#2E1A17", "#5A2C26", "#FF8A50", "#5E6672",
]
ENDPOINTS = [
    "/auth/me", "/auth/register", "/auth/verify-email", "/auth/resend-code",
    "/auth/login", "/auth/login/verify-otp", "/auth/google/start",
    "/auth/forgot-password", "/auth/forgot-password/verify-code",
    "/auth/reset-password", "/auth/logout", "/auth/logout-all",
    "/profile", "/profile/preferences", "/profile/change-password",
    "/profile/account", "/reference/locations", "/reference/materials",
    "/projects", "/calculate", "/report", "/calc/tool",
    "/duplicate", "/notifications", "/notifications/read-all",
    "/support/tickets", "/guide/content",
    "/admin/notifications", "/admin/emails/send", "/admin/tickets",
    "/admin/logs/emails",
]

results: list[tuple[bool, str]] = []


def check(ok: bool, label: str, detail: str = "") -> None:
    results.append((bool(ok), label + (f" — {detail}" if detail else "")))


def read(path: Path) -> str:
    if not path.exists():
        check(False, f"dosya yok: {path.relative_to(ROOT)}")
        return ""
    return path.read_text(encoding="utf-8")


def check_csp(index: str, css: str) -> None:
    check(THEME_INIT.exists(), "theme-init.js mevcut")
    ti = read(THEME_INIT) if THEME_INIT.exists() else ""
    check('src="theme-init.js"' in index, "head içinde theme-init.js (CSP script-src 'self')")
    check(not re.search(r"<script(?![^>]*\bsrc=)[^>]*>", index),
          "satır içi <script> bloğu yok")
    check("fonts.googleapis.com" not in index and "fonts.gstatic.com" not in index,
          "harici Google Fonts bağlantısı yok")
    check("data-theme-pref" in ti and "matchMedia" in ti,
          "theme-init ilk boyamada temayı uygular")
    check("JetBrains" not in css and "--font-mono" not in css,
          "tek yazı tipi ailesi (JetBrains Mono yok)")


def check_tools(js: str) -> None:
    ids = ["radiator", "pipe", "pressure-pump", "ufh",
           "heat-pump", "natural-gas", "boiler", "u-value"]
    for tid in ids:
        check(f'key: "{tid}"' in js, f"hızlı araç kimliği: {tid}")
    for label, pattern in [
        ("radyatör heat_loss_W", r'heat_loss_W: n\("heat_loss_W"\)'),
        ("radyatör koşullu q_ref", r'if \(n\("q_ref_W_per_m"\) > 0\) rad\.q_ref_w_per_m'),
        ("pompa W dönüşümü", r'heat_load_W: n\("heat_load_kW"\) \* 1000'),
        ("pompa mm->m", r'inner_diameter_m: n\("pipe_inner_mm"\) / 1000'),
        ("doğalgaz mm", r'inner_diameter_mm: n\("pipe_inner_mm"\)'),
        ("doğalgaz girdi modu", r'if \(i\.input_mode === "power"\)'),
        ("U katman kalınlığı m", r'thickness_m: num\(l\.thickness_cm\) / 100'),
        ("U lambda kcal", r'lambda_kcal_mhC: Number\(l\.lambda_W_mK\) \* 0\.859845'),
    ]:
        check(bool(re.search(pattern, js)), label)
    check("1.163" not in js, "U değerinde çift çarpım (1.163) yok")
    check("tool: \"u-value\"" in js, "sihirbaz katman aracı u-value")


def check_flag_display(js: str) -> None:
    check("effectiveWindy" in js and "suggested_windy_region" in js,
          "önerilen rüzgarlı bölge sözleşmesi")
    check("l.is_flagged === true" in js and "line-through" in js,
          "şüpheli ilçe seçicide ham değer üstü çizili")
    check('"önerilen "' in js or '"önerilen " +' in js,
          "seçicide önerilen sıcaklık yanında")
    check("Kaydedilecek:" in js, "flag-panel kayıt özeti")


def check_a11y(js: str, css: str) -> None:
    check("appRoot.inert = true" in js and "authRoot.inert = true" in js,
          "sheet açıkken arka plan inert")
    check("opener.focus()" in js or "data-focus-id" in js,
          "sheet kapanınca tetikleyiciye odak dönüşü")
    check(":focus:not(:focus-visible)" in css, "fare odağında halka kapatılır")
    check(".otp-box:focus-visible" in css, "OTP kutusunda görünür odak halkası")
    check("--color-control-border" in css, "kontrol kenarlık tokenı")
    check("--color-on-danger" in css, "danger üstü metin tokenı")
    check("--color-success-soft" in css, "başarı yumuşak zemin tokenı")
    check("grid-template-columns: repeat(6, 1fr)" in css, "OTP 6 sütun ızgara")
    check("min-width: 44px; max-width: 48px" in css, "OTP kutusu 44–48 px")
    check("wizardSummaryAside" in js and "home-grid" in js,
          "sihirbaz masaüstü iki kolon")
    check("appshell-max" not in css, "ölü .appshell-max kuralı yok")


def check_files() -> tuple[str, str, str]:
    index, css, js = read(INDEX), read(CSS), read(JS)
    check(bool(index) and bool(css) and bool(js), "index.html, styles.css, app.js mevcut")
    node = shutil.which("node")
    if node and js:
        proc = subprocess.run([node, "--check", str(JS)], capture_output=True, text=True)
        check(proc.returncode == 0, "node --check app.js", proc.stderr.strip()[:200])
    else:
        check(False, "node bulunamadı, sözdizimi denetlenemedi")
    return index, css, js


def check_auth(index: str, js: str) -> None:
    check('id="authRoot"' in index and 'id="appRoot"' in index,
          "auth ve app kabuğu ayrı")
    check('id="boot"' in index, "açılışta oturum kontrol ekranı var")
    check("authRoot.hidden = false" in js and "appRoot.hidden = true" in js,
          "oturum yoksa yalnızca auth gösterilir")
    check(not re.search(r"guest|misafir|profilsiz|login\.html", js, re.IGNORECASE),
          "misafir girişi ve login.html yönlendirmesi yok")
    check('get("/auth/me")' in js, "açılışta /auth/me oturum kontrolü")

    for label, pattern in [
        ("Google ile Devam Et düğmesi", r'"Google ile Devam Et"'),
        ("A1 e-posta alanı", r'autocomplete = "email"'),
        ("A1 şifre alanı", r'autocomplete = opts\.autocomplete \|\| "current-password"'),
        ("A1 şifre göster/gizle", r'"pass-toggle"'),
        ("A1 şifremi unuttum", r'forgot: true'),
        ("KVKK onay kutusu", r'id = "termsAccepted"'),
        ("KVKK sürümü kilitli", r'v1\.0-2026-12'),
        ("pazarlama onayı ayrı", r'id = "marketingOptIn"'),
        ("pazarlama varsayılan işaretsiz", r'marketing\.type = "checkbox"'),
        ("Login OTP adımı", r'"login_otp"'),
        ("challenge_token", r'challenge_token'),
        ("doğrulanmamış hesap yönlendirmesi", r'"verify_email"'),
        ("şifre sıfırlama kodu doğrulama", r'/auth/forgot-password/verify-code'),
        ("reset_token akışı", r'reset_token'),
        ("eski oturumları iptal", r'/auth/reset-password'),
    ]:
        check(bool(re.search(pattern, js)), label)

    check(js.count('class="otp-box"') == 0 and "otp-box" in js,
          "6 kutu OTP bileşeni (döngüyle üretilir)")
    check("for (i = 0; i < 6; i++)" in js, "OTP altı ayrı kutu")
    check('box.addEventListener("paste"' in js, "panodan OTP yapıştırma")
    check('event.key === "Backspace"' in js, "Backspace ile geri dönüş")
    check("state.otpCooldown = 60" in js and "startCooldown" in js,
          "60 sn geri sayım")
    check('id = "resendBtn"' in js, "kodu tekrar gönder")
    check("Kalan deneme hakkı" in js, "kalan deneme bilgisi")
    check("OTP_MAX_ATTEMPTS" in js, "5 hatalı denemede kod iptali")
    check('state.devOtp' in js, "DEV dev_otp bandı")
    check('aria-label", "6 haneli doğrulama kodu' in js, "OTP grubu erişilebilir")
    check('btn.setAttribute("aria-busy", "true")' in js, "yükleniyor durumu aria-busy")
    check("E-posta veya şifre hatalı." in js, "nötr giriş hatası")
    check('class="shake"' in js or '"shake"' in js, "hatalı kodda sarsıntı geri bildirimi")


def check_onboarding(js: str) -> None:
    check("var PROFESSIONS = [" in js, "meslek grubu listesi tanımlı")
    for p in PROFESSIONS:
        check(f'"{p}"' in js, f"meslek grubu: {p}")
    check('"Ticari"' in js and '"Bireysel"' in js, "kullanım tipi iki seçenek")
    check("usage_type: usage" in js, "onboarding usage_type gönderir")
    check("full_name: fullName" in js, "onboarding full_name gönderir")
    check("profession_group: selected" in js, "onboarding profession_group gönderir")
    check(re.search(r'fullName\.length < 2', js), "isim en az 2 karakter")
    check("maxLength = 80" in js, "isim en fazla 80 karakter")
    forbidden = re.search(r'id="(?:company|firm|chamber|mmo)|name="(?:company|chamber_no|mmo_no)"', js)
    check(not forbidden, "firma / MMO giriş alanı yok")
    check("Firma adı ve MMO sicil no istenmez, saklanmaz." in js,
          "firma/MMO istenmediği yazılı")


def check_main(js: str, index: str) -> None:
    check("bell-badge" in js and '"Bildirimler"' in js, "üst barda bildirim zili ve rozeti")
    check("renderCriticalBanner" in js and "critical-banner" in js,
          "kritik admin banner'ı üst bar altında")
    check('"avatar"' in js, "üst barda profil avatarı")
    for w in FLAGGED:
        check(w in js, f"şüpheli ilçe: {w}")
    check("flag-panel" in js, "flag-panel bileşeni var")
    check("w.location.is_flagged && !w.confirmedFlag" in js,
          "onaylanmadan adım 2'ye geçiş engelli")
    check(DISCLAIMER in js, "zorunlu sorumluluk uyarısı app.js içinde")
    check("function disclaimerBox" in js, "kapatılamaz uyarı bileşeni")
    check('"Yeni Hesap Başlat"' in js, "boş durumda tek belirgin CTA")
    check("empty-card" in js and "technicalDrawing" in js,
          "teknik çizimli boş durum kartı")
    check("Henüz kayıtlı projeniz yok" in js, "sahte proje yok, temiz boş durum")
    check('search-input' in js and "filterRows" in js, "proje arama/filtreleme")
    check("/duplicate" in js, "proje çoğaltma")
    check('confirmDelete' in js, "onaylı silme")
    check("Taslak otomatik kaydedildi" in js, "auto-save göstergesi")
    check("openNotifications" in js, "bildirim merkezi sheet")
    check("/notifications/read-all" in js, "tümünü okundu işaretle")
    check("/report" in js, "tek tıkla rapor")
    for tab in ["Projeler", "Araçlar", "Rehber", "Profil"]:
        check(tab in index, f"alt sekme: {tab}")


def check_wizard(js: str) -> None:
    for label, pattern in [
        ("3 adımlı sihirbaz", r'\[\["Konum", 1\], \["Mahaller", 2\], \["Sonuç", 3\]\]'),
        ("548 ilçe araması", r'/reference/locations'),
        ("malzeme seçici", r'/reference/materials'),
        ("net alan koruması", r'Net duvar alanı 0 veya negatif olamaz'),
        ("EN 442 metraj", r'Radyatör & metraj'),
        (">2000 mm bölme", r'piece_count'),
        ("Rust motor çağrısı", r'/calculate'),
        ("hızlı araç ucu", r'/calc/tool'),
    ]:
        check(bool(re.search(pattern, js)), label)


def check_profile(js: str) -> None:
    for label, pattern in [
        ("Kişisel Bilgiler bölümü", r'"Kişisel Bilgiler"'),
        ("Ayarlar bölümü", r'"Ayarlar"'),
        ("Rehber & Destek bölümü", r'"Rehber & Destek"'),
        ("Çıkış Yap bölümü", r'"Çıkış Yap"'),
        ("tema açık/koyu/sistem", r'\["light", "Açık"\], \["dark", "Koyu"\], \["system", "Sistem"\]'),
        ("tema sunucuya kaydı", r'theme_preference: pref'),
        ("sistem teması canlı izleme", r'addEventListener\("change", onChange\)'),
        ("FOUC'suz ilk boyama", r'data-theme-pref'),
        ("şifre değiştirme", r'/profile/change-password'),
        ("tüm cihazlardan çıkış", r'/auth/logout-all'),
        ("bildirim tercihleri", r'email_marketing_opt_in: checked'),
        ("güvenlik maili kapatılamaz notu", r'Güvenlik ve doğrulama mailleri kapatılamaz'),
        ("hesap silme onay metni", r'HESABIMI SIL'),
        ("hesap silme ucu", r'/profile/account'),
        ("destek formu", r'/support/tickets'),
        ("rehber içeriği", r'/guide/content'),
    ]:
        check(bool(re.search(pattern, js)), label)


def check_admin(js: str) -> None:
    check('state.user.role !== "admin"' in js or "role !== 'admin'" in js,
          "admin RBAC kapısı")
    check('user.role === "admin"' in js, "admin menüsü yalnız admin")
    for tab in ["Bildirim Gönder", "Özel E-posta", "Destek Talepleri", "Gönderim Logları"]:
        check(tab in js, f"admin sekmesi: {tab}")
    for label, pattern in [
        ("admin bildirim ucu", r'/admin/notifications'),
        ("kritik banner önceliği", r'critical_banner'),
        ("admin e-posta ucu", r'/admin/emails/send'),
        ("destek talepleri ucu", r'/admin/tickets'),
        ("gönderim logları ucu", r'/admin/logs/emails'),
        ("izin yok sayısı raporu", r'skipped_opt_out'),
    ]:
        check(bool(re.search(pattern, js)), label)


def check_states_and_a11y(js: str, css: str) -> None:
    for label, pattern in [
        ("Skeleton Loading", r'skeleton'),
        ("Empty State", r'state-card'),
        ("Error + Tekrar Dene", r'Tekrar dene'),
        ("Toast/Snackbar", r'toast'),
    ]:
        check(bool(re.search(pattern, js + css)), label)
    check(":focus-visible" in css, "görünür odak halkası")
    check("prefers-reduced-motion" in css, "hareket azaltma desteği")
    check("prefers-color-scheme" in js, "sistem teması medya sorgusu")
    check("aria-live" in js or "aria-live" in read(INDEX), "canlı bölge bildirimi")
    check('aria-modal' in js, "sheet/drawer aria-modal")
    heights = [int(h) for h in re.findall(r"min-height:\s*(\d+)px", css)]
    check(bool(heights) and all(h >= 44 for h in heights),
          "tüm min-height değerleri >= 44 px", f"{sorted(set(heights))}")
    check("height: 100dvh" in css, "app-shell 100dvh")
    check("grid-template-columns: repeat(4, minmax(0, 1fr))" in css,
          "mobil alt gezinme 4 sütun")
    check("@media (min-width: 1024px)" in css, "masaüstü kırılımı")
    check("drawerIn" in css, "masaüstünde drawer")
    check("tabular-nums" in css, "tabular-nums rakamlar")
    check('--font-sans: "Inter"' in css, "Inter yazı tipi")


def check_style(css: str) -> None:
    for token in LIGHT_TOKENS:
        check(token.upper() in css.upper(), f"Light token: {token}")
    for token in DARK_TOKENS:
        check(token.upper() in css.upper(), f"Dark token: {token}")
    check('[data-theme="dark"]' in css, "koyu tema bloğu")
    check("--radius-control: 8px" in css and "--radius-card: 12px" in css
          and "--radius-panel: 16px" in css, "yarıçap tokenları 8/12/16")
    check("--space-4: 16px" in css, "4 px boşluk ızgarası")
    check(not re.search(r"linear-gradient\([^)]*(?:#|rgb)", css)
          or css.count("linear-gradient") == 1, "degrade yüzey yok (yalnız skeleton)")
    check("text-shadow" not in css, "metin gölgesi yok")
    check(".otp-box" in css and "max-width: 48px" in css and "height: 56px" in css,
          "OTP kutuları 48×56 (esnek 44–48)")


def check_api(js: str) -> None:
    for endpoint in ENDPOINTS:
        check(endpoint in js, f"API yolu: {endpoint}")
    check('credentials: "include"' in js, "oturum çerezi gönderiliyor")
    check('init.headers["Content-Type"] = "application/json"' in js or '"Content-Type": "application/json"' in js, "JSON istek başlığı")
    check("ApiError" in js, "yapılandırılmış API hatası")
    check("data.error" in js, "standart hata zarfı okunuyor")
    check("401" in js, "401 oturum kaybı yönetimi")


def check_xss(js: str) -> None:
    dynamic = re.findall(r"innerHTML\s*=\s*([^;]+);", js)
    allowed = [d for d in dynamic if re.fullmatch(r'\s*ICONS\[[^\]]+\]\s*\|\|\s*""\s*', d)
               or "technicalDrawing" in d or d.strip().startswith("'<svg")]
    check(len(allowed) == len(dynamic),
          "innerHTML yalnızca sabit SVG ikonlarıyla",
          f"{len(dynamic)} kullanım, {len(allowed)} statik")
    check("textContent" in js, "dinamik metin textContent ile")


def main() -> int:
    index, css, js = check_files()
    if js:
        check_auth(index, js)
        check_onboarding(js)
        check_main(js, index)
        check_wizard(js)
        check_tools(js)
        check_flag_display(js)
        check_profile(js)
        check_admin(js)
        check_states_and_a11y(js, css)
        check_a11y(js, css)
        check_api(js)
        check_xss(js)
    if css:
        check_style(css)
    if index and css:
        check_csp(index, css)

    guide = FRONT / "guide_content.json"
    if guide.exists():
        try:
            json.loads(guide.read_text(encoding="utf-8"))
            check(True, "guide_content.json geçerli JSON")
        except Exception as exc:  # noqa: BLE001
            check(False, "guide_content.json geçerli JSON", str(exc)[:120])

    passed = sum(1 for ok, _ in results if ok)
    for ok, label in results:
        print(f"{'PASS' if ok else 'FAIL'}  {label}")
    print(f"\n{passed}/{len(results)} PASS")
    failed = [label for ok, label in results if not ok]
    if failed:
        print("Başarısız:", json.dumps(failed, ensure_ascii=False, indent=2))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
