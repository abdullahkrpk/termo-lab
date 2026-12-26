//! Gömülü referans verisi (548 yerleşim, 190 malzeme, TS 2164 çizelgeleri).
//!
//! Veri derleme anında crate'e gömülür: API, FFI ve WASM istemcileri dosya
//! sistemi olmadan aynı referansı kullanır. Kaynak dosyalar `data/` altındadır.

use crate::error::{EngineError, EngineResult};
use serde::Serialize;
use serde_json::Value;
use std::sync::OnceLock;

const MAIN_JSON: &str = include_str!("../../../data/isi_kaybi_verileri.json");
const EK2_JSON: &str = include_str!("../../../data/ek2_dogrulama_raporu.json");

fn main_value() -> &'static Value {
    static MAIN: OnceLock<Value> = OnceLock::new();
    MAIN.get_or_init(|| {
        serde_json::from_str(MAIN_JSON).expect("gömülü isi_kaybi_verileri.json geçersiz")
    })
}

fn ek2_value() -> &'static Value {
    static EK2: OnceLock<Value> = OnceLock::new();
    EK2.get_or_init(|| {
        serde_json::from_str(EK2_JSON).expect("gömülü ek2_dogrulama_raporu.json geçersiz")
    })
}

/// Türkçe karakterlerden bağımsız, küçük harfli arama anahtarı.
pub fn normalize_tr(text: &str) -> String {
    text.chars()
        .map(|c| match c {
            'ç' | 'Ç' => 'c',
            'ğ' | 'Ğ' => 'g',
            'ı' | 'İ' => 'i',
            'ö' | 'Ö' => 'o',
            'ş' | 'Ş' => 's',
            'ü' | 'Ü' => 'u',
            'â' => 'a',
            'î' => 'i',
            'û' => 'u',
            other => other,
        })
        .collect::<String>()
        .to_lowercase()
        .trim()
        .to_string()
}

/// Bir TS 2164 çizelgesini döner (`table_3_14_H_factor` gibi).
pub fn table(name: &str) -> EngineResult<&'static Value> {
    main_value()
        .get(name)
        .ok_or_else(|| EngineError::invalid(format!("Çizelge bulunamadı: {name}")))
}

/// 548 yerleşimin ham listesi.
pub fn settlements() -> &'static [Value] {
    main_value()
        .get("ek2_settlements")
        .and_then(Value::as_array)
        .map(Vec::as_slice)
        .unwrap_or(&[])
}

/// 190 yapı malzemesinin ham listesi.
pub fn materials() -> &'static [Value] {
    main_value()
        .get("ek1_materials")
        .and_then(Value::as_array)
        .map(Vec::as_slice)
        .unwrap_or(&[])
}

#[derive(Debug, Clone, Serialize)]
pub struct Settlement {
    pub name: String,
    pub province: Option<String>,
    pub design_temp_c: Option<f64>,
    pub windy_region: bool,
    pub raw_code: Option<String>,
    pub is_flagged: bool,
    pub suggested_temp_c: Option<f64>,
    pub suggested_windy_region: Option<bool>,
    pub alternative_temp_c: Option<f64>,
    pub flag_reason: Option<String>,
}

fn flag_entry(name: &str) -> Option<&'static Value> {
    ek2_value()
        .get("flagged_settlements")
        .and_then(Value::as_array)?
        .iter()
        .find(|item| {
            item.get("name")
                .and_then(Value::as_str)
                .map(|n| normalize_tr(n) == normalize_tr(name))
                .unwrap_or(false)
        })
}

fn f64_of(value: &Value, key: &str) -> Option<f64> {
    value.get(key).and_then(Value::as_f64)
}

/// Yerleşimi Ek-2 doğrulama raporuyla birleştirerek döner.
pub fn settlement(name: &str) -> Option<Settlement> {
    let key = normalize_tr(name);
    let raw = settlements().iter().find(|item| {
        item.get("name")
            .and_then(Value::as_str)
            .map(|n| normalize_tr(n) == key)
            .unwrap_or(false)
    })?;

    let base_name = raw.get("name")?.as_str()?.to_string();
    let extra = flag_entry(&base_name);
    let hard_flagged = crate::constants::is_flagged_district(&base_name);
    let is_flagged = hard_flagged || extra.is_some();

    let (suggested, suggested_windy, alternative, province, reason) = if let Some(entry) = extra {
        (
            f64_of(entry, "suggested_temp_c"),
            entry
                .get("suggested_windy_region")
                .or_else(|| entry.get("windy_region"))
                .and_then(Value::as_bool),
            f64_of(entry, "alternative_temp_c"),
            entry
                .get("province")
                .and_then(Value::as_str)
                .map(str::to_string),
            entry
                .get("flag_reason")
                .and_then(Value::as_str)
                .map(str::to_string),
        )
    } else {
        (
            None,
            None,
            None,
            None,
            is_flagged.then(|| "Şüpheli Ek-2 kaydı; mühendis doğrulaması gerekir.".to_string()),
        )
    };

    Some(Settlement {
        name: base_name,
        province,
        design_temp_c: f64_of(raw, "design_temp_c"),
        windy_region: raw
            .get("windy_region")
            .and_then(Value::as_bool)
            .unwrap_or(false),
        raw_code: raw
            .get("raw_code")
            .and_then(Value::as_str)
            .map(str::to_string),
        is_flagged,
        suggested_temp_c: suggested,
        suggested_windy_region: suggested_windy,
        alternative_temp_c: alternative,
        flag_reason: reason,
    })
}

/// İl/ilçe araması (Türkçe karakter duyarsız).
pub fn search_settlements(query: &str) -> Vec<Settlement> {
    let q = normalize_tr(query);
    settlements()
        .iter()
        .filter_map(|item| item.get("name").and_then(Value::as_str))
        .filter(|name| q.is_empty() || normalize_tr(name).contains(&q))
        .filter_map(settlement)
        .collect()
}

/// TS 825 iklim bölgesi (1 en ılıman, 4 en soğuk).
pub fn climate_zone_for_temp(temp_c: f64) -> u8 {
    if temp_c >= -4.0 {
        1
    } else if temp_c >= -8.0 {
        2
    } else if temp_c >= -13.0 {
        3
    } else {
        4
    }
}
