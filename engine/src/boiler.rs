//! M3 - Kazan / kombi kapasitesi ve standart cihaz kademesi önerisi.

use crate::constants::{kcal_h_to_kw, W_TO_KCAL_H};
use crate::error::{EngineError, EngineResult};
use serde::{Deserialize, Serialize};

pub const STANDARD_CAPACITIES_KW: [u32; 28] = [
    12, 18, 20, 24, 28, 35, 45, 50, 65, 90, 115, 150, 200, 250, 300, 350, 400, 500, 600, 700, 800,
    900, 1000, 1200, 1400, 1600, 1800, 2000,
];

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct BoilerInput {
    pub total_heat_loss_kcal_h: f64,
    #[serde(default = "default_safety")]
    pub safety_factor: f64,
    #[serde(default, rename = "dhw_load_kW", alias = "dhw_load_kw")]
    pub dhw_load_kw: f64,
}

fn default_safety() -> f64 {
    0.10
}

impl Default for BoilerInput {
    fn default() -> Self {
        Self {
            total_heat_loss_kcal_h: 0.0,
            safety_factor: default_safety(),
            dhw_load_kw: 0.0,
        }
    }
}

#[derive(Debug, Clone, Serialize)]
pub struct BoilerOutput {
    #[serde(rename = "total_heat_loss_kW")]
    pub total_heat_loss_kw: f64,
    #[serde(rename = "required_capacity_kW")]
    pub required_capacity_kw: f64,
    #[serde(rename = "required_capacity_kcal_h")]
    pub required_capacity_kcal_h: f64,
    #[serde(rename = "recommended_standard_kW")]
    pub recommended_standard_kw: u32,
    pub safety_factor: f64,
    pub dhw_load_kw: f64,
}

/// Gereken kapasiteyi karşılayan en küçük standart kademe.
pub fn recommend_standard_capacity(required_kw: f64, ladder: &[u32]) -> u32 {
    for capacity in ladder {
        if *capacity as f64 >= required_kw - 1e-9 {
            return *capacity;
        }
    }
    *ladder.last().unwrap_or(&2000)
}

/// Kazan/kombi kapasitesi ve önerilen standart kademe.
pub fn size_boiler(input: &BoilerInput) -> EngineResult<BoilerOutput> {
    crate::error::ensure_finite(input.total_heat_loss_kcal_h, "total_heat_loss_kcal_h")?;
    crate::error::ensure_finite(input.safety_factor, "safety_factor")?;
    crate::error::ensure_finite(input.dhw_load_kw, "dhw_load_kW")?;
    if input.total_heat_loss_kcal_h < 0.0 {
        return Err(EngineError::invalid("Toplam ısı kaybı negatif olamaz"));
    }
    if input.safety_factor < 0.0 {
        return Err(EngineError::invalid("Emniyet payı negatif olamaz"));
    }
    if input.dhw_load_kw < 0.0 {
        return Err(EngineError::invalid("KSS/boyler yükü negatif olamaz"));
    }

    let total_kw = kcal_h_to_kw(input.total_heat_loss_kcal_h);
    let required_kw = total_kw * (1.0 + input.safety_factor) + input.dhw_load_kw;
    let required_kcal_h = required_kw * 1000.0 * W_TO_KCAL_H;

    Ok(BoilerOutput {
        total_heat_loss_kw: total_kw,
        required_capacity_kw: required_kw,
        required_capacity_kcal_h: required_kcal_h,
        recommended_standard_kw: recommend_standard_capacity(required_kw, &STANDARD_CAPACITIES_KW),
        safety_factor: input.safety_factor,
        dhw_load_kw: input.dhw_load_kw,
    })
}
