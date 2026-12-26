//! M6 - Yerden ısıtma, ısı pompası ve doğalgaz (<=50 mbar).

use crate::boiler::recommend_standard_capacity;
use crate::constants::{NATURAL_GAS_VELOCITY_COEFF, RENOUARD_COEFF_LOW_P};
use crate::error::{EngineError, EngineResult};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct UfhInput {
    pub area_m2: f64,
    #[serde(default = "default_spacing")]
    pub spacing_cm: f64,
    #[serde(default = "default_pipe_spec")]
    pub pipe_spec: String,
    #[serde(default = "default_allowance")]
    pub connection_allowance_ratio: f64,
    #[serde(default = "default_max_loop")]
    pub max_loop_length_m: f64,
}

fn default_spacing() -> f64 {
    15.0
}
fn default_pipe_spec() -> String {
    "16x2".into()
}
fn default_allowance() -> f64 {
    0.10
}
fn default_max_loop() -> f64 {
    90.0
}

#[derive(Debug, Clone, Serialize)]
pub struct UfhOutput {
    pub pipe_m_per_m2: f64,
    pub total_pipe_length_m: f64,
    pub loop_count: u32,
    pub manifold_ports: u32,
    pub avg_loop_length_m: f64,
    pub loop_length_ok: bool,
    pub max_loop_length_m: f64,
    pub pipe_spec: String,
    pub inner_diameter_mm: f64,
    pub spacing_cm: f64,
}

fn ufh_inner_mm(pipe_spec: &str) -> Option<f64> {
    match pipe_spec {
        "16x2" => Some(12.0),
        "17x2" => Some(13.0),
        "20x2" => Some(16.0),
        _ => None,
    }
}

/// Yerden ısıtma ön metrajı: boru uzunluğu, devre ve kollektör ağız sayısı.
pub fn ufh(input: &UfhInput) -> EngineResult<UfhOutput> {
    crate::error::ensure_finite(input.area_m2, "area_m2")?;
    crate::error::ensure_finite(input.spacing_cm, "spacing_cm")?;
    crate::error::ensure_finite(
        input.connection_allowance_ratio,
        "connection_allowance_ratio",
    )?;
    crate::error::ensure_finite(input.max_loop_length_m, "max_loop_length_m")?;
    if input.area_m2 <= 0.0 {
        return Err(EngineError::invalid("Alan pozitif olmalıdır"));
    }
    if input.spacing_cm <= 0.0 {
        return Err(EngineError::invalid("Döşeme aralığı pozitif olmalıdır"));
    }
    if input.max_loop_length_m <= 0.0 {
        return Err(EngineError::invalid(
            "Maksimum devre uzunluğu pozitif olmalıdır",
        ));
    }
    if input.connection_allowance_ratio < 0.0 {
        return Err(EngineError::invalid("Bağlantı payı negatif olamaz"));
    }
    let inner_mm = ufh_inner_mm(&input.pipe_spec).ok_or_else(|| {
        EngineError::invalid(format!("Desteklenmeyen boru tipi: {}", input.pipe_spec))
    })?;

    let pipe_m_per_m2 = 100.0 / input.spacing_cm;
    let total_length = input.area_m2 * pipe_m_per_m2 * (1.0 + input.connection_allowance_ratio);
    let loop_count = ((total_length / input.max_loop_length_m).ceil() as u32).max(1);
    let avg_loop = total_length / loop_count as f64;

    Ok(UfhOutput {
        pipe_m_per_m2,
        total_pipe_length_m: total_length,
        loop_count,
        manifold_ports: loop_count,
        avg_loop_length_m: avg_loop,
        loop_length_ok: avg_loop <= input.max_loop_length_m,
        max_loop_length_m: input.max_loop_length_m,
        pipe_spec: input.pipe_spec.clone(),
        inner_diameter_mm: inner_mm,
        spacing_cm: input.spacing_cm,
    })
}

pub const HEAT_PUMP_CAPACITIES_KW: [u32; 17] = [
    5, 7, 9, 12, 16, 20, 25, 30, 35, 40, 50, 60, 70, 80, 100, 120, 150,
];

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct HeatPumpInput {
    #[serde(rename = "building_loss_kW")]
    pub building_loss_kw: f64,
    #[serde(default = "default_zone")]
    pub climate_zone: u8,
    #[serde(default = "default_flow_temp")]
    pub flow_temp_c: f64,
    #[serde(default)]
    pub zone_factor: Option<f64>,
    #[serde(default)]
    pub flow_temp_factor: Option<f64>,
}

fn default_zone() -> u8 {
    3
}
fn default_flow_temp() -> f64 {
    45.0
}

#[derive(Debug, Clone, Serialize)]
pub struct HeatPumpOutput {
    #[serde(rename = "required_capacity_kW")]
    pub required_capacity_kw: f64,
    #[serde(rename = "recommended_standard_kW")]
    pub recommended_standard_kw: u32,
    pub cop_min: f64,
    pub cop_max: f64,
    pub bivalent_check_required: bool,
    pub zone_factor: f64,
    pub flow_temp_factor: f64,
    pub climate_zone: u8,
    pub flow_temp_c: f64,
}

fn zone_defaults(zone: u8) -> Option<(f64, f64, f64)> {
    match zone {
        1 => Some((1.10, 3.4, 4.0)),
        2 => Some((1.14, 3.1, 3.7)),
        3 => Some((1.18, 2.8, 3.3)),
        4 => Some((1.22, 2.5, 3.0)),
        _ => None,
    }
}

/// Bina ısı kaybı ve iklim/tasarım rejimine göre ısı pompası seçimi.
pub fn heat_pump(input: &HeatPumpInput) -> EngineResult<HeatPumpOutput> {
    crate::error::ensure_finite(input.building_loss_kw, "building_loss_kW")?;
    crate::error::ensure_finite(input.flow_temp_c, "flow_temp_c")?;
    if let Some(zone_factor) = input.zone_factor {
        crate::error::ensure_finite(zone_factor, "zone_factor")?;
    }
    if let Some(flow_temp_factor) = input.flow_temp_factor {
        crate::error::ensure_finite(flow_temp_factor, "flow_temp_factor")?;
    }
    if input.building_loss_kw <= 0.0 {
        return Err(EngineError::invalid("Bina ısı kaybı pozitif olmalıdır"));
    }
    let (default_zf, cop_min, cop_max) = zone_defaults(input.climate_zone)
        .ok_or_else(|| EngineError::invalid("İklim bölgesi 1-4 arasında olmalıdır"))?;
    let zf = input.zone_factor.unwrap_or(default_zf);
    let ftf = input
        .flow_temp_factor
        .unwrap_or(1.0 + (input.flow_temp_c - 35.0) * 0.008);
    let required = input.building_loss_kw * zf * ftf;

    Ok(HeatPumpOutput {
        required_capacity_kw: required,
        recommended_standard_kw: recommend_standard_capacity(required, &HEAT_PUMP_CAPACITIES_KW),
        cop_min,
        cop_max,
        bivalent_check_required: input.climate_zone >= 3 || input.flow_temp_c >= 45.0,
        zone_factor: zf,
        flow_temp_factor: ftf,
        climate_zone: input.climate_zone,
        flow_temp_c: input.flow_temp_c,
    })
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct NaturalGasInput {
    pub inner_diameter_mm: f64,
    pub equivalent_length_m: f64,
    #[serde(rename = "flow_rate_Nm3_h", default)]
    pub flow_rate_nm3_h: Option<f64>,
    /// Isıl güç (kW); debi verilmezse TS 7363 Hu = 8250 kcal/Nm³ ile çevrilir.
    #[serde(rename = "power_kW", default)]
    pub power_kw: Option<f64>,
    #[serde(default = "default_specific_gravity", alias = "specific_gravity_S")]
    pub specific_gravity_s: f64,
    #[serde(default = "default_max_dp")]
    pub max_dp_mbar: f64,
    #[serde(default = "default_max_velocity")]
    pub max_velocity_m_s: f64,
    #[serde(default = "default_operating_pressure")]
    pub operating_pressure_mbar: f64,
}

fn default_specific_gravity() -> f64 {
    0.62
}
fn default_max_dp() -> f64 {
    1.8
}
fn default_max_velocity() -> f64 {
    6.0
}
fn default_operating_pressure() -> f64 {
    21.0
}

#[derive(Debug, Clone, Serialize)]
pub struct NaturalGasOutput {
    pub dp_mbar: f64,
    pub velocity_m_s: f64,
    pub dp_ok: bool,
    pub velocity_ok: bool,
    pub status: &'static str,
    pub max_dp_mbar: f64,
    pub max_velocity_m_s: f64,
    pub operating_pressure_mbar: f64,
}

/// TS 7363 Renouard düşük basınç (<=50 mbar) basınç kaybı ve hız kontrolü.
pub fn natural_gas(input: &NaturalGasInput) -> EngineResult<NaturalGasOutput> {
    // Hu = 8250 kcal/Nm³ (TS 7363) => 9,593 kWh/Nm³.
    const KWH_PER_NM3: f64 = 9.593;
    let flow_rate = match (input.flow_rate_nm3_h, input.power_kw) {
        (Some(flow), _) => flow,
        (None, Some(power)) => {
            let power = crate::error::ensure_finite(power, "power_kW")?;
            if power < 0.0 {
                return Err(EngineError::invalid("Isıl güç negatif olamaz"));
            }
            power / KWH_PER_NM3
        }
        (None, None) => {
            return Err(EngineError::invalid(
                "flow_rate_Nm3_h veya power_kW alanlarından biri zorunludur",
            ))
        }
    };
    let flow_rate = crate::error::ensure_finite(flow_rate, "flow_rate_Nm3_h")?;
    crate::error::ensure_finite(input.inner_diameter_mm, "inner_diameter_mm")?;
    crate::error::ensure_finite(input.equivalent_length_m, "equivalent_length_m")?;
    crate::error::ensure_finite(input.specific_gravity_s, "specific_gravity_s")?;
    crate::error::ensure_finite(input.max_dp_mbar, "max_dp_mbar")?;
    crate::error::ensure_finite(input.max_velocity_m_s, "max_velocity_m_s")?;
    crate::error::ensure_finite(input.operating_pressure_mbar, "operating_pressure_mbar")?;
    if input.inner_diameter_mm <= 0.0 {
        return Err(EngineError::invalid("İç çap pozitif olmalıdır"));
    }
    if input.equivalent_length_m < 0.0 || flow_rate < 0.0 {
        return Err(EngineError::invalid("Uzunluk ve debi negatif olamaz"));
    }
    if input.specific_gravity_s <= 0.0 {
        return Err(EngineError::invalid("Özgül ağırlık pozitif olmalıdır"));
    }
    if input.operating_pressure_mbar > 50.0 {
        return Err(EngineError::invalid(
            "Bu araç yalnızca ≤50 mbar doğalgaz tesisatı içindir",
        ));
    }

    let dp = RENOUARD_COEFF_LOW_P
        * input.specific_gravity_s
        * input.equivalent_length_m
        * flow_rate.powf(1.82)
        * input.inner_diameter_mm.powf(-4.82);
    let velocity = NATURAL_GAS_VELOCITY_COEFF * flow_rate / input.inner_diameter_mm.powi(2);
    let dp_ok = dp <= input.max_dp_mbar;
    let velocity_ok = velocity <= input.max_velocity_m_s;
    let status = match (dp_ok, velocity_ok) {
        (true, true) => "uygun",
        (false, false) => "basinc_ve_hiz_asimi",
        (false, true) => "basinc_kaybi_asimi",
        (true, false) => "hiz_asimi",
    };

    Ok(NaturalGasOutput {
        dp_mbar: dp,
        velocity_m_s: velocity,
        dp_ok,
        velocity_ok,
        status,
        max_dp_mbar: input.max_dp_mbar,
        max_velocity_m_s: input.max_velocity_m_s,
        operating_pressure_mbar: input.operating_pressure_mbar,
    })
}
