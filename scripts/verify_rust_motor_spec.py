"""TDD sözleşme doğrulama betiği: V2_RUST_MOTOR_DOGRULAMA.md <-> veri/şema/motor hizalaması."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC_PATH = ROOT / "v2" / "docs" / "V2_RUST_MOTOR_DOGRULAMA.md"
GOLDEN_PATH = ROOT / "data" / "golden_test_vectors.json"
EK2_PATH = ROOT / "data" / "ek2_dogrulama_raporu.json"
SCHEMA_PATH = ROOT / "v2" / "db" / "schema_v2.sql"

DISCLAIMER = "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır."

REQUIRED_ERROR_CODES = [
    "INVALID_NET_AREA",
    "INVALID_TEMPERATURE_DELTA",
    "INVALID_PHYSICAL_PARAMETER",
    "NON_FINITE_INPUT",
    "PRESSURE_OUT_OF_SCOPE_MVP",
    "EXCEEDS_MAX_PIPE_CAPACITY",
    "FLAGGED_SETTLEMENT",
    "FLAGGED_SETTLEMENT_OVERRIDE",
    "UNKNOWN_TOOL",
    "PAYLOAD_TOO_LARGE",
]

REQUIRED_SETTLEMENT_FIELDS = [
    "is_flagged: bool",
    "suggested_temp_c: Option<f64>",
    "suggested_windy_region: Option<bool>",
    "alternative_temp_c: Option<f64>",
    "flag_reason: Option<String>",
]


def fmt_num(val: float | int) -> str:
    if isinstance(val, int) or (isinstance(val, float) and val.is_integer()):
        return str(int(val))
    return f"{val:g}"


def run_checks() -> tuple[int, int]:
    passed = 0
    failed = 0

    def check(name: str, condition: bool, detail: str = "") -> None:
        nonlocal passed, failed
        if condition:
            passed += 1
            print(f"[PASS] {name}")
        else:
            failed += 1
            print(f"[FAIL] {name}" + (f" -> {detail}" if detail else ""))

    check("spec_exists", SPEC_PATH.is_file(), str(SPEC_PATH))
    if not SPEC_PATH.is_file():
        return passed, failed

    spec = SPEC_PATH.read_text(encoding="utf-8")
    gv = json.loads(GOLDEN_PATH.read_text(encoding="utf-8"))
    ek2 = json.loads(EK2_PATH.read_text(encoding="utf-8"))
    schema = SCHEMA_PATH.read_text(encoding="utf-8")

    # 1. Zorunlu sorumluluk uyarısı ve onboarding sınırı
    check("mandatory_disclaimer_verbatim", DISCLAIMER in spec)
    check(
        "onboarding_boundary_locked",
        "yalnızca Ad Soyad ve Meslek Grubu" in spec
        and "Firma adı ve MMO Sicil No kesinlikle alınmaz" in spec,
    )

    # 2. 16 altın test vektörü + exact rel_tol / abs_tol satır eşleşmesi
    vectors = gv["vectors"]
    check("golden_vector_source_count_16", len(vectors) == 16, f"found={len(vectors)}")
    for vec in vectors:
        vid = vec["id"]
        tol = vec["tolerances"]
        if not tol:
            check(f"vector_tol_{vid}", False, "vektör toleransı boş")
            continue
        row_match = re.search(rf"^\|[^\n]*{re.escape(vid)}[^\n]*\|$", spec, re.MULTILINE)
        if not row_match:
            check(f"vector_row_{vid}", False, "satır bulunamadı")
            continue
        row = row_match.group(0)
        tol_cell = [c.strip() for c in row.strip("|").split("|")][-1]
        missing_parts: list[str] = []
        if "rel_tol" in tol:
            rt = fmt_num(tol["rel_tol"])
            if rt not in tol_cell:
                missing_parts.append(f"rel_tol={rt}")
        if "abs_tol" in tol:
            at = fmt_num(tol["abs_tol"])
            if at not in tol_cell:
                missing_parts.append(f"abs_tol={at}")
        check(
            f"vector_tol_{vid}",
            not missing_parts,
            f"eksik tolerans: {missing_parts} | hücre: {tol_cell}",
        )

    # 3. 4 şüpheli ilçe + Rust Settlement veri modeli alanları
    flagged = ek2["flagged_settlements"]
    check("ek2_flagged_count_4", len(flagged) == 4, f"found={len(flagged)}")
    for item in flagged:
        name = item["name"]
        raw_val = str(item["raw_value"])
        sug_t = fmt_num(item["suggested_temp_c"])
        row_match = re.search(rf"^\|[^\n]*{re.escape(name)}[^\n]*\|$", spec, re.MULTILINE)
        ok = (
            row_match is not None
            and raw_val in row_match.group(0)
            and sug_t in row_match.group(0)
        )
        check(f"flagged_district_{name}", ok, f"raw={raw_val}, suggested={sug_t}")

    for field in REQUIRED_SETTLEMENT_FIELDS:
        check(f"rust_settlement_field_{field.split(':')[0]}", field in spec, field)

    # 4. Sıfır / negatif / sonlu-olmayan girdi hata kodları sözleşmesi
    for code in REQUIRED_ERROR_CODES:
        check(f"error_code_{code}", code in spec, f"{code} şartnamede yok")

    # 5. Radyatör 100 mm yuvarlama, 2000 mm bölme ve BOM çarpımı + hidrolik/gaz kuralları
    check(
        "radiator_rounding_and_bom_rules",
        all(
            token in spec
            for token in [
                "100.0",
                "400 mm",
                "2000.0",
                "radiator_valves",
                "lockshield_valves",
                "air_vent_plug_sets",
                "wall_brackets",
            ]
        ),
    )
    check(
        "hydraulic_and_gas_rules",
        all(token in spec for token in ["Swamee-Jain", "Colebrook-White", "23200.0", "50.0", "6.0"]),
    )

    # 6. Şema kapanış durumu ve v2/engine v0.1.0 gerçek kod denetim bulguları
    schema_fixed = (
        "IN (1, 2, 3)" in schema
        and "'İK'" in schema
        and "gross_area_m2 > deducted_area_m2" in schema
    )
    check("schema_v2_actual_fixes_present", schema_fixed)
    check(
        "spec_marks_schema_findings_closed",
        "KAPANDI" in spec and "34/34" in spec,
        "schema_v2.sql kapanış durumu şartnamede güncellenmeli",
    )
    check(
        "spec_documents_engine_v010_audit_gaps",
        all(
            token in spec
            for token in [
                "suggested_windy_region",
                "isi_kaybi_run_tool_json",
                "catch_unwind",
                "256 KB",
                "29/29",
            ]
        ),
        "v2/engine v0.1.0 canlı denetim bulguları eksik",
    )

    return passed, failed


def main() -> int:
    passed, failed = run_checks()
    total = passed + failed
    print(f"\nSONUÇ: {passed}/{total} PASS, {failed} FAIL")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
