//! M2 - Radyatör seçimi ve teferruat metrajı (EN 442).

use crate::error::{EngineError, EngineResult};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

pub const DEFAULT_Q_REF_W_PER_M: [(u32, f64); 5] = [
    (300, 870.0),
    (400, 1160.0),
    (500, 1450.0),
    (600, 1740.0),
    (900, 2610.0),
];

pub fn radiator_type_factor(radiator_type: &str) -> f64 {
    match radiator_type {
        "10P" => 0.62,
        "11PK" => 0.78,
        "21PKP" => 0.90,
        "22PKKP" => 1.00,
        "33PKKPKP" => 1.40,
        _ => 1.0,
    }
}

pub const MIN_LENGTH_MM: f64 = 400.0;
pub const MAX_LENGTH_MM: f64 = 3000.0;
pub const MAX_PIECE_LENGTH_MM: f64 = 2000.0;

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RadiatorInput {
    #[serde(alias = "heat_loss_W")]
    pub heat_loss_w: f64,
    #[serde(default = "default_type")]
    pub radiator_type: String,
    #[serde(default = "default_height")]
    pub height_mm: u32,
    #[serde(default, alias = "q_ref_W_per_m")]
    pub q_ref_w_per_m: Option<f64>,
    #[serde(default = "default_ref_dt")]
    pub ref_dt_c: f64,
    #[serde(default = "default_supply")]
    pub supply_temp_c: f64,
    #[serde(default = "default_return")]
    pub return_temp_c: f64,
    #[serde(default = "default_room")]
    pub room_temp_c: f64,
    #[serde(default = "default_exponent")]
    pub exponent_n: f64,
}

fn default_type() -> String {
    "22PKKP".into()
}
fn default_height() -> u32 {
    600
}
fn default_ref_dt() -> f64 {
    50.0
}
fn default_supply() -> f64 {
    70.0
}
fn default_return() -> f64 {
    55.0
}
fn default_room() -> f64 {
    20.0
}
fn default_exponent() -> f64 {
    1.3
}

impl Default for RadiatorInput {
    fn default() -> Self {
        Self {
            heat_loss_w: 0.0,
            radiator_type: default_type(),
            height_mm: default_height(),
            q_ref_w_per_m: None,
            ref_dt_c: default_ref_dt(),
            supply_temp_c: default_supply(),
            return_temp_c: default_return(),
            room_temp_c: default_room(),
            exponent_n: default_exponent(),
        }
    }
}

#[derive(Debug, Clone, Serialize)]
pub struct Bom {
    pub radiator_valves: u32,
    pub lockshield_valves: u32,
    pub air_vent_plug_sets: u32,
    pub wall_brackets: u32,
}

#[derive(Debug, Clone, Serialize)]
pub struct RadiatorOutput {
    pub dt_mean_c: f64,
    pub correction_factor: f64,
    #[serde(rename = "q_regime_W_per_m")]
    pub q_regime_w_per_m: f64,
    pub raw_length_mm: f64,
    pub piece_count: u32,
    pub piece_length_mm: u32,
    pub total_length_mm: u32,
    #[serde(rename = "installed_capacity_W")]
    pub installed_capacity_w: f64,
    pub radiator_type: String,
    pub height_mm: u32,
    pub bom: Bom,
}

/// EN 442: ΔT_ort ve (ΔT_ort/ΔT_ref)^n düzeltmesi.
pub fn regime_correction(
    q_ref_w_per_m: f64,
    supply_temp_c: f64,
    return_temp_c: f64,
    room_temp_c: f64,
    ref_dt_c: f64,
    exponent_n: f64,
) -> EngineResult<(f64, f64, f64)> {
    if ref_dt_c <= 0.0 {
        return Err(EngineError::invalid(
            "Referans sıcaklık farkı pozitif olmalıdır",
        ));
    }
    let dt_mean = (supply_temp_c + return_temp_c) / 2.0 - room_temp_c;
    if dt_mean <= 0.0 {
        return Err(EngineError::invalid(
            "Ortalama su-oda sıcaklık farkı pozitif olmalıdır",
        ));
    }
    let factor = (dt_mean / ref_dt_c).powf(exponent_n);
    Ok((dt_mean, factor, q_ref_w_per_m * factor))
}

/// Her radyatör parçası için teferruat; parça başına çarpılır.
pub fn compute_bom(piece_count: u32, piece_length_mm: u32) -> EngineResult<Bom> {
    if piece_count < 1 {
        return Err(EngineError::invalid("Parça sayısı en az 1 olmalıdır"));
    }
    let brackets_per_piece = if piece_length_mm <= 1600 { 2 } else { 3 };
    Ok(Bom {
        radiator_valves: piece_count,
        lockshield_valves: piece_count,
        air_vent_plug_sets: piece_count,
        wall_brackets: brackets_per_piece * piece_count,
    })
}

fn round_up(value: f64, step: f64) -> f64 {
    (value / step - 1e-9).ceil() * step
}

/// Radyatör boyutlandırma: rejim düzeltmesi, 100 mm yuvarlama, 2000 mm bölme, BOM.
pub fn size_radiator(input: &RadiatorInput) -> EngineResult<RadiatorOutput> {
    crate::error::ensure_finite(input.heat_loss_w, "heat_loss_W")?;
    crate::error::ensure_finite(input.supply_temp_c, "supply_temp_c")?;
    crate::error::ensure_finite(input.return_temp_c, "return_temp_c")?;
    crate::error::ensure_finite(input.room_temp_c, "room_temp_c")?;
    crate::error::ensure_finite(input.ref_dt_c, "ref_dt_c")?;
    crate::error::ensure_finite(input.exponent_n, "exponent_n")?;
    if let Some(q_ref) = input.q_ref_w_per_m {
        crate::error::ensure_finite(q_ref, "q_ref_W_per_m")?;
    }
    if input.heat_loss_w <= 0.0 {
        return Err(EngineError::invalid("Isı kaybı pozitif olmalıdır"));
    }
    let q_ref = match input.q_ref_w_per_m {
        Some(value) => value,
        None => {
            let base = DEFAULT_Q_REF_W_PER_M
                .iter()
                .find(|(h, _)| *h == input.height_mm)
                .map(|(_, q)| *q)
                .unwrap_or(1740.0);
            base * radiator_type_factor(&input.radiator_type)
        }
    };
    if q_ref <= 0.0 {
        return Err(EngineError::invalid("Referans ısıl güç pozitif olmalıdır"));
    }

    let (dt_mean, correction, q_regime) = regime_correction(
        q_ref,
        input.supply_temp_c,
        input.return_temp_c,
        input.room_temp_c,
        input.ref_dt_c,
        input.exponent_n,
    )?;
    let raw_length_mm = input.heat_loss_w / q_regime * 1000.0;

    // 2000 mm üstü eşit parçalara bölünür (parça başına en fazla 2000 mm).
    let piece_count = if raw_length_mm <= MAX_PIECE_LENGTH_MM {
        1
    } else {
        (raw_length_mm / MAX_PIECE_LENGTH_MM).ceil() as u32
    };
    let mut piece_length_mm = round_up(raw_length_mm / piece_count as f64, 100.0);
    piece_length_mm = piece_length_mm.clamp(MIN_LENGTH_MM, MAX_LENGTH_MM);
    let total_length_mm = piece_length_mm * piece_count as f64;
    let installed_capacity_w = q_regime * total_length_mm / 1000.0;

    Ok(RadiatorOutput {
        dt_mean_c: dt_mean,
        correction_factor: correction,
        q_regime_w_per_m: q_regime,
        raw_length_mm,
        piece_count,
        piece_length_mm: piece_length_mm as u32,
        total_length_mm: total_length_mm as u32,
        installed_capacity_w,
        radiator_type: input.radiator_type.clone(),
        height_mm: input.height_mm,
        bom: compute_bom(piece_count, piece_length_mm as u32)?,
    })
}

/// Teferruat listesini JSON anahtarlarına çevirir (API sözleşmesi).
pub fn bom_as_map(bom: &Bom) -> BTreeMap<&'static str, u32> {
    let mut map = BTreeMap::new();
    map.insert("radiator_valves", bom.radiator_valves);
    map.insert("lockshield_valves", bom.lockshield_valves);
    map.insert("air_vent_plug_sets", bom.air_vent_plug_sets);
    map.insert("wall_brackets", bom.wall_brackets);
    map
}
