//! M5 - Darcy-Weisbach basınç kaybı ve sirkülasyon pompası seçimi.

use crate::constants::{
    G, LAMINAR_RE_MAX, STEEL_ROUGHNESS_M, WATER_NU_50C_M2_S, WATER_RHO_KG_M3, W_TO_KCAL_H,
};
use crate::error::{EngineError, EngineResult};
use serde::{Deserialize, Serialize};

/// Swamee-Jain açık formülü (türbülanslı sürtünme faktörü).
pub fn swamee_jain(re: f64, inner_diameter_m: f64, roughness_m: f64) -> f64 {
    if re <= 0.0 || inner_diameter_m <= 0.0 {
        return 0.0;
    }
    let term = roughness_m / (3.7 * inner_diameter_m) + 5.74 / re.powf(0.9);
    0.25 / term.log10().powi(2)
}

/// Colebrook-White denkleminin sabit nokta çözümü (raporlama için).
pub fn colebrook_white(re: f64, inner_diameter_m: f64, roughness_m: f64) -> f64 {
    if re <= 0.0 || inner_diameter_m <= 0.0 {
        return 0.0;
    }
    let relative = roughness_m / (3.7 * inner_diameter_m);
    let mut f = swamee_jain(re, inner_diameter_m, roughness_m);
    if f <= 0.0 {
        f = 0.03;
    }
    for _ in 0..100 {
        let inner = relative + 2.51 / (re * f.sqrt());
        let next = 1.0 / (-2.0 * inner.log10()).powi(2);
        if (next - f).abs() < 1e-10 {
            return next;
        }
        f = next;
    }
    f
}

/// Re'ye göre laminer (64/Re) veya türbülanslı (Swamee-Jain) faktör.
pub fn friction_factor(re: f64, inner_diameter_m: f64, roughness_m: f64) -> (f64, &'static str) {
    if re <= 0.0 {
        return (0.0, "zero");
    }
    if re < LAMINAR_RE_MAX {
        return (64.0 / re, "laminar");
    }
    (swamee_jain(re, inner_diameter_m, roughness_m), "turbulent")
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct DarcyInput {
    pub inner_diameter_m: f64,
    pub length_m: f64,
    #[serde(default, rename = "flow_rate_L_s", alias = "flow_rate_l_s")]
    pub flow_rate_l_s: Option<f64>,
    #[serde(default)]
    pub velocity_m_s: Option<f64>,
    #[serde(default = "default_rho")]
    pub rho_kg_m3: f64,
    #[serde(default = "default_nu")]
    pub kinematic_viscosity_m2_s: f64,
    #[serde(default = "default_roughness")]
    pub roughness_m: f64,
    #[serde(default)]
    pub sum_zeta: f64,
    #[serde(default)]
    pub pipe_nominal: Option<String>,
}

fn default_rho() -> f64 {
    WATER_RHO_KG_M3
}
fn default_nu() -> f64 {
    WATER_NU_50C_M2_S
}
fn default_roughness() -> f64 {
    STEEL_ROUGHNESS_M
}

#[derive(Debug, Clone, Serialize)]
pub struct DarcyOutput {
    pub area_m2: f64,
    pub velocity_m_s: f64,
    pub rho_kg_m3: f64,
    pub roughness_m: f64,
    pub pipe_nominal: Option<String>,
    pub reynolds: f64,
    pub flow_regime: &'static str,
    pub friction_factor: f64,
    pub friction_factor_swamee_jain: f64,
    pub friction_factor_colebrook_white: f64,
    #[serde(rename = "dp_friction_Pa")]
    pub dp_friction_pa: f64,
    pub head_loss_mss: f64,
    #[serde(rename = "dp_local_Pa")]
    pub dp_local_pa: f64,
    #[serde(rename = "dp_total_Pa")]
    pub dp_total_pa: f64,
}

/// Sürekli + yerel basınç kaybı ve basma yüksekliği (mSS).
pub fn darcy_weisbach(input: &DarcyInput) -> EngineResult<DarcyOutput> {
    crate::error::ensure_finite(input.inner_diameter_m, "inner_diameter_m")?;
    crate::error::ensure_finite(input.length_m, "length_m")?;
    crate::error::ensure_finite(input.rho_kg_m3, "rho_kg_m3")?;
    crate::error::ensure_finite(input.kinematic_viscosity_m2_s, "kinematic_viscosity_m2_s")?;
    crate::error::ensure_finite(input.roughness_m, "roughness_m")?;
    crate::error::ensure_finite(input.sum_zeta, "sum_zeta")?;
    if let Some(flow_rate) = input.flow_rate_l_s {
        crate::error::ensure_finite(flow_rate, "flow_rate_L_s")?;
    }
    if let Some(velocity) = input.velocity_m_s {
        crate::error::ensure_finite(velocity, "velocity_m_s")?;
    }
    if input.inner_diameter_m <= 0.0 {
        return Err(EngineError::invalid("İç çap pozitif olmalıdır"));
    }
    if input.length_m < 0.0 || input.sum_zeta < 0.0 {
        return Err(EngineError::invalid(
            "Uzunluk ve yerel direnç negatif olamaz",
        ));
    }
    if input.kinematic_viscosity_m2_s <= 0.0 || input.rho_kg_m3 <= 0.0 {
        return Err(EngineError::invalid(
            "Yoğunluk ve kinematik viskozite pozitif olmalıdır",
        ));
    }

    let area = std::f64::consts::PI * input.inner_diameter_m.powi(2) / 4.0;
    let velocity = match input.velocity_m_s {
        Some(value) => value,
        None => match input.flow_rate_l_s {
            Some(value) => (value / 1000.0) / area,
            None => {
                return Err(EngineError::invalid(
                    "flow_rate_L_s veya velocity_m_s verilmelidir",
                ))
            }
        },
    };
    if velocity < 0.0 {
        return Err(EngineError::invalid("Hız negatif olamaz"));
    }

    let base = |reynolds: f64,
                regime: &'static str,
                lambda: f64,
                swamee: f64,
                colebrook: f64,
                dp_friction: f64,
                head: f64,
                dp_local: f64| DarcyOutput {
        area_m2: area,
        velocity_m_s: velocity,
        rho_kg_m3: input.rho_kg_m3,
        roughness_m: input.roughness_m,
        pipe_nominal: input.pipe_nominal.clone(),
        reynolds,
        flow_regime: regime,
        friction_factor: lambda,
        friction_factor_swamee_jain: swamee,
        friction_factor_colebrook_white: colebrook,
        dp_friction_pa: dp_friction,
        head_loss_mss: head,
        dp_local_pa: dp_local,
        dp_total_pa: dp_friction + dp_local,
    };

    // Sıfır debi koruması: bölme yok, tüm kayıplar 0.
    if velocity == 0.0 {
        return Ok(base(0.0, "zero", 0.0, 0.0, 0.0, 0.0, 0.0, 0.0));
    }

    let re = velocity * input.inner_diameter_m / input.kinematic_viscosity_m2_s;
    let (lambda, regime) = friction_factor(re, input.inner_diameter_m, input.roughness_m);
    let dynamic = input.rho_kg_m3 * velocity.powi(2) / 2.0;
    let dp_friction = lambda * (input.length_m / input.inner_diameter_m) * dynamic;
    let dp_local = input.sum_zeta * dynamic;
    let head = dp_friction / (input.rho_kg_m3 * G);

    Ok(base(
        re,
        regime,
        lambda,
        swamee_jain(re, input.inner_diameter_m, input.roughness_m),
        colebrook_white(re, input.inner_diameter_m, input.roughness_m),
        dp_friction,
        head,
        dp_local,
    ))
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PumpInput {
    #[serde(rename = "heat_load_W")]
    pub heat_load_w: f64,
    #[serde(default = "default_supply")]
    pub supply_temp_c: f64,
    #[serde(default = "default_return")]
    pub return_temp_c: f64,
    #[serde(default, rename = "delta_T_c", alias = "delta_t_c")]
    pub delta_t_c: Option<f64>,
    #[serde(rename = "critical_head_mSS", default)]
    pub critical_head_mss: f64,
    #[serde(default = "default_flow_safety")]
    pub flow_safety_factor: f64,
    #[serde(default = "default_head_safety")]
    pub head_safety_factor: f64,
}

fn default_supply() -> f64 {
    70.0
}
fn default_return() -> f64 {
    55.0
}
fn default_flow_safety() -> f64 {
    0.05
}
fn default_head_safety() -> f64 {
    0.10
}

#[derive(Debug, Clone, Serialize)]
pub struct PumpOutput {
    pub heat_load_kcal_h: f64,
    pub delta_t_c: f64,
    pub design_flow_m3_h: f64,
    pub pump_flow_m3_h: f64,
    #[serde(rename = "pump_head_mSS")]
    pub pump_head_mss: f64,
    #[serde(rename = "recommended_pump_head_mSS")]
    pub recommended_pump_head_mss: f64,
    pub flow_safety_factor: f64,
    pub head_safety_factor: f64,
}

fn round_up(value: f64, step: f64) -> f64 {
    (value / step - 1e-9).ceil() * step
}

/// Pompa debisi (%5 emniyet) ve basma yüksekliği (%10 emniyet, üst standart).
pub fn pump_selection(input: &PumpInput) -> EngineResult<PumpOutput> {
    crate::error::ensure_finite(input.heat_load_w, "heat_load_W")?;
    crate::error::ensure_finite(input.supply_temp_c, "supply_temp_c")?;
    crate::error::ensure_finite(input.return_temp_c, "return_temp_c")?;
    crate::error::ensure_finite(input.critical_head_mss, "critical_head_mSS")?;
    crate::error::ensure_finite(input.flow_safety_factor, "flow_safety_factor")?;
    crate::error::ensure_finite(input.head_safety_factor, "head_safety_factor")?;
    if let Some(delta_t) = input.delta_t_c {
        crate::error::ensure_finite(delta_t, "delta_T_c")?;
    }
    if input.heat_load_w < 0.0 {
        return Err(EngineError::invalid("Isı yükü negatif olamaz"));
    }
    if input.critical_head_mss < 0.0 {
        return Err(EngineError::invalid(
            "Kritik basma yüksekliği negatif olamaz",
        ));
    }
    let dt = input
        .delta_t_c
        .unwrap_or(input.supply_temp_c - input.return_temp_c);
    if dt <= 0.0 {
        return Err(EngineError::invalid("Sıcaklık farkı pozitif olmalıdır"));
    }

    let heat_kcal = input.heat_load_w * W_TO_KCAL_H;
    let design_flow = heat_kcal / (1000.0 * dt);
    let pump_flow = design_flow * (1.0 + input.flow_safety_factor);
    let pump_head = input.critical_head_mss * (1.0 + input.head_safety_factor);
    Ok(PumpOutput {
        heat_load_kcal_h: heat_kcal,
        delta_t_c: dt,
        design_flow_m3_h: design_flow,
        pump_flow_m3_h: pump_flow,
        pump_head_mss: pump_head,
        recommended_pump_head_mss: round_up(pump_head, 0.5),
        flow_safety_factor: input.flow_safety_factor,
        head_safety_factor: input.head_safety_factor,
    })
}
