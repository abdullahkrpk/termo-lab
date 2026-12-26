#!/usr/bin/env python3
"""V2 onboarding sözleşmesi denetimi (web).

Kural (SVG 5 aşamalı akış, Wave 2):
  Kayıt sonrası ilk kurulum YALNIZCA üç zorunlu alan alır:
  `full_name`, `usage_type` (Ticari | Bireysel), `profession_group` (6 değer).
  Firma adı (company), MMO sicil no (chamber_no / mmo_no) ve default_province
  hiçbir ekranda alan olarak bulunmaz, şemada sütun olarak yer almaz.

Arayüz artık `v2/frontend/app.js` içindeki ONBOARDING aşamasıdır;
`onboarding.html` yalnızca eski bağlantılar için yönlendirme sayfasıdır.

Bu betik gerçek dosyaları okur, tahmin etmez. Başarısızlıkta exit 1.

Kullanım:
  python v2/scripts/check_onboarding_contract.py
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
V2 = ROOT / "v2"
INDEX = V2 / "frontend" / "index.html"
APP = V2 / "frontend" / "app.js"
REDIRECT = V2 / "frontend" / "onboarding.html"
SCHEMA = V2 / "db" / "schema_v2.sql"

PROFESSIONS = [
    "Makina Mühendisi",
    "Tesisat Ustası / Tekniker",
    "Mimar / İnşaat",
    "Firma / Taahhüt",
    "Öğrenci / Akademik",
    "Diğer",
]
DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."

FORBIDDEN_FIELD_RE = re.compile(
    r"""(?:
        name\s*=\s*["'](?:company|company_name|firm|firm_name|office|office_name|
                             chamber_no|mmo_no|mmo|chamber|sicil)["']
      | id\s*=\s*["'](?:company|firm|office|chamber|mmo)["']
      | \b(?:chamber_no|mmo_no|company_name)\b
    )""",
    re.IGNORECASE | re.VERBOSE,
)
FORBIDDEN_COLUMNS = {"company", "company_name", "chamber_no", "mmo_no", "office_name"}

results: list[tuple[bool, str]] = []


def check(ok: bool, label: str, detail: str = "") -> None:
    results.append((bool(ok), label + (f" — {detail}" if detail else "")))


def read(path: Path) -> str:
    if not path.exists():
        check(False, f"dosya bulunamadı: {path.relative_to(ROOT)}")
        return ""
    return path.read_text(encoding="utf-8")


def strip_sql_comments(sql: str) -> str:
    out = []
    for line in sql.splitlines():
        idx = line.find("--")
        out.append(line if idx < 0 else line[:idx])
    return "\n".join(out)


def check_ui() -> None:
    app = read(APP)
    index = read(INDEX)
    redirect = read(REDIRECT)
    if not app:
        return

    check('"Profilini tamamla"' in app, "onboarding başlığı app.js içinde")
    check("usage_type: usage" in app, "usage_type gövdede gönderilir")
    check("full_name: fullName" in app, "full_name gövdede gönderilir")
    check("profession_group: selected" in app, "profession_group gövdede gönderilir")
    check(re.search(r"fullName\.length < 2", app) is not None, "isim en az 2 karakter")
    check("maxLength = 80" in app, "isim en fazla 80 karakter")
    check('["Ticari", "Bireysel"]' in app or ('"Ticari"' in app and '"Bireysel"' in app),
          "kullanım tipi iki seçenek")

    chips = re.findall(
        r'"(Makina Mühendisi|Tesisat Ustası / Tekniker|Mimar / İnşaat|'
        r'Firma / Taahhüt|Öğrenci / Akademik|Diğer)"',
        app,
    )
    unique = list(dict.fromkeys(chips))
    check(unique == PROFESSIONS, "6 meslek grubu sırası ve metni şemayla aynı", f"{len(unique)} adet")

    check(not FORBIDDEN_FIELD_RE.search(app), "firma/MMO alanı yok")
    check("Firma adı ve MMO sicil no istenmez, saklanmaz." in app,
          "firma/MMO istenmediği yazılı")
    check('setAttribute("role", "radiogroup")' in app or 'role=\"radiogroup\"' in app,
          "seçim grupları radiogroup olarak işaretli")
    check(DISCLAIMER in app or DISCLAIMER in index, "sorumluluk uyarısı ekranda")
    check('for = "fullName"' in app or 'setAttribute("for", "fullName")' in app,
          "ad soyad alanı etiketli")
    check('aria-live' in index or 'aria-live' in app, "canlı durum bölgesi var")
    check('setAttribute("role", "alert")' in app, "hata özeti role=alert")
    check('setAttribute("role", "radio")' in app and '"aria-checked"' in app,
          "tek seçim klavye ile gezilebilir radio")
    check("index.html" in redirect, "onboarding.html index.html'e yönlendirir")


def check_schema() -> None:
    sql = strip_sql_comments(read(SCHEMA))
    if not sql:
        return
    users = re.search(r"CREATE TABLE (?:IF NOT EXISTS )?users\s*\(([\s\S]*?)\n\);", sql)
    check(users is not None, "users tablosu okunabildi")
    if not users:
        return
    body = users.group(1)
    columns = {m.group(1).lower() for m in re.finditer(r"^\s+([a-z_]+)\s{2,}", body, re.MULTILINE)}
    check("usage_type" in columns, "users.usage_type sütunu var")
    check("profession_group" in columns, "users.profession_group sütunu var")
    check("onboarding_completed" in columns, "users.onboarding_completed sütunu var")
    check(not (FORBIDDEN_COLUMNS & columns), "firma/MMO sütunu yok",
          f"{sorted(FORBIDDEN_COLUMNS & columns)}")


def main() -> int:
    check_ui()
    check_schema()
    passed = sum(1 for ok, _ in results if ok)
    for ok, label in results:
        print(f"{'PASS' if ok else 'FAIL'}  {label}")
    print(f"\n{passed}/{len(results)} PASS")
    if passed != len(results):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
