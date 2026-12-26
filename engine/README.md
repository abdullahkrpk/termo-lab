# isi-kaybi-engine (V2 Rust çekirdeği)

TS 825 / TS 2164 ısı kaybı ve tesisat hesap motoru. Tek doğruluk kaynağı:
aynı crate API (JSON), Flutter (`dart:ffi`) ve Web (WASM hedefi) tarafından
kullanılır.

## Kapsam

| Modül | Hesap | Girdi/Çıktı |
|---|---|---|
| M1 | Isı kaybı (TS 2164): katmanlı K/U, mahal kaybı, ZD/ZW/ZH, sızıntı, dükkan | `RoomHeatLossInput` → `RoomHeatLossOutput` |
| M2 | Radyatör (EN 442), 2000 mm üstü bölme + BOM çarpımı | `RadiatorInput` → `RadiatorOutput` |
| M3 | Kazan/kombi kapasitesi ve standart kademe | `BoilerInput` → `BoilerOutput` |
| M4 | Boru çapı ve hız (çelik tablo / PPR hız) | `PipeInput` → `PipeOutput` |
| M5 | Darcy-Weisbach + pompa (sıfır debi korumalı) | `DarcyInput`, `PumpInput` |
| M6 | Yerden ısıtma (TS EN 1264), ısı pompası, doğalgaz ≤50 mbar | `UfhInput`, `HeatPumpInput`, `NaturalGasInput` |

Veri derleme anında gömülüdür (`src/data.rs`): `data/isi_kaybi_verileri.json`
(548 yerleşim, 190 malzeme, Çizelge 3.3–3.14) ve
`data/ek2_dogrulama_raporu.json`. 4 şüpheli ilçe (`Kahta`, `Bozcaada`,
`Kuşadası`, `Yunak`) her zaman `is_flagged: true` döner; ham değer sessizce
kullanılmaz, `suggested_temp_c` ve uyarı ayrı taşınır.

## Kullanım (Rust)

```rust
use isi_kaybi_engine::{calculate_project, run_tool};
use serde_json::json;

let project = json!({
    "settlementName": "ANKARA",
    "rooms": [{
        "name": "Salon",
        "indoorTempC": 22.0,
        "elements": [{
            "symbol": "DD",
            "gross_area_m2": 18.2,
            "deducted_area_m2": 4.2,
            "K_kcal_m2hC": 0.4564
        }]
    }]
});
let result = calculate_project(&project)?;

let radiator = run_tool("radiator", &json!({ "heat_loss_W": 1850.0 }))?;
# Ok::<(), isi_kaybi_engine::EngineError>(())
```

## Kullanım (Flutter / dart:ffi)

`cargo build --release` sonrası `isi_kaybi_engine.dll` / `.so` / `.a` üretilir.
C ABI (JSON girer, JSON çıkar):

- `isi_kaybi_calculate_project_json(payload) -> char*`
- `isi_kaybi_run_tool_json(tool_id, payload) -> char*`
- `isi_kaybi_u_value_json(payload) -> char*`
- `isi_kaybi_reference_json() -> char*` (548 yerleşim + bayraklar)
- `isi_kaybi_free_string(ptr)`

Dönen nesne `{ "ok": true, "data": ... }` veya
`{ "ok": false, "error": { "error_code", "message", "http_status" } }`.

## Doğrulama

```powershell
$env:Path="D:\rust\.cargo\bin;$env:Path"
cargo test
cargo build --release
```

- 16/16 altın vektör (`tests/golden_vectors.rs`, toleranslar vektör
  dosyasındaki `rel_tol`/`abs_tol`).
- 5 zorunlu kenar durumu + JSON/FFI sözleşmesi
  (`tests/critical_cases.rs`, `src/ffi.rs` testleri).
- Toplam **31 test** yeşil.

## Tasarım kararları

- Tüm sayılar `f64`; birim dönüşümleri v1 motoruyla birebir
  (`1 kcal/h = 1,163 W`, `1 mSS = 9806,65 Pa`).
- Basınç kaybında sıfır debi `flow_regime = "zero"`, tüm kayıplar 0;
  sıfır/negatif viskozite ve yoğunluk açık `422` hatası verir (bölme yok).
- Radyatör 2000 mm üstü eşit parçalara bölünür; BOM parça sayısıyla çarpılır.
- Hatalar `EngineError { error_code, message, http_status = 422 }` olarak
  serileşir; `INVALID_NET_AREA` ayrı kod taşır.

## Sertlestirme (Faz 2)

- `Settlement` yapisinda `suggested_windy_region` alani; `Bozcaada` ve
  `Kusadasi` oneri modunda `windy_region = true` kullanir.
- C ABI girislerinde `catch_unwind` (panic sizmaz) ve `256 KB` govde siniri
  (`PAYLOAD_TOO_LARGE`, HTTP 413).
- `isi_kaybi_run_tool_json` gercek hata kodlarini korur (`UNKNOWN_TOOL`,
  `INVALID_NET_AREA`, `FLAGGED_SETTLEMENT`, ...); `ENGINE_ERROR` ile ezmez.
- `f64::is_finite()` korumasi (`NON_FINITE_INPUT`) ve API girdilerinde
  `#[serde(deny_unknown_fields)]`.
- Toplam test: 5 FFI + 11 kritik + 15 altin vektor = **31**.
