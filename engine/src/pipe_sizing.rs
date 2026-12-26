//! M4 - Boru çapı seçimi ve akış hızı kontrolü.

use crate::constants::{KCAL_H_TO_W, WATER_CP_EXCEL_KJ_KG_C, WATER_RHO_KG_M3, W_TO_KCAL_H};
use crate::error::{EngineError, EngineResult};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy)]
pub struct SteelPipe {
    pub nominal: &'static str,
    pub dn: u32,
    pub inner_mm: f64,
    pub cap_dt20_kcal_h: f64,
}

pub const STEEL_PIPES: [SteelPipe; 9] = [
    SteelPipe {
        nominal: "1/2\"",
        dn: 15,
        inner_mm: 15.0,
        cap_dt20_kcal_h: 3600.0,
    },
    SteelPipe {
        nominal: "3/4\"",
        dn: 20,
        inner_mm: 20.0,
        cap_dt20_kcal_h: 8200.0,
    },
    SteelPipe {
        nominal: "1\"",
        dn: 25,
        inner_mm: 25.0,
        cap_dt20_kcal_h: 17000.0,
    },
    SteelPipe {
        nominal: "1 1/4\"",
        dn: 32,
        inner_mm: 32.0,
        cap_dt20_kcal_h: 37900.0,
    },
    SteelPipe {
        nominal: "1 1/2\"",
        dn: 40,
        inner_mm: 40.0,
        cap_dt20_kcal_h: 56000.0,
    },
    SteelPipe {
        nominal: "2\"",
        dn: 50,
        inner_mm: 50.0,
        cap_dt20_kcal_h: 101000.0,
    },
    SteelPipe {
        nominal: "2 1/2\"",
        dn: 65,
        inner_mm: 65.0,
        cap_dt20_kcal_h: 227000.0,
    },
    SteelPipe {
        nominal: "3\"",
        dn: 80,
        inner_mm: 80.0,
        cap_dt20_kcal_h: 351000.0,
    },
    SteelPipe {
        nominal: "4\"",
        dn: 100,
        inner_mm: 100.0,
        cap_dt20_kcal_h: 594000.0,
    },
];

#[derive(Debug, Clone, Copy)]
pub struct PprPipe {
    pub nominal: &'static str,
    pub inner_mm: f64,
}

pub const PPR_PIPES: [PprPipe; 8] = [
    PprPipe {
        nominal: "Ø20 PPR",
        inner_mm: 13.2,
    },
    PprPipe {
        nominal: "Ø25 PPR",
        inner_mm: 16.6,
    },
    PprPipe {
        nominal: "Ø32 PPR",
        inner_mm: 21.2,
    },
    PprPipe {
        nominal: "Ø40 PPR",
        inner_mm: 26.6,
    },
    PprPipe {
        nominal: "Ø50 PPR",
        inner_mm: 33.2,
    },
    PprPipe {
        nominal: "Ø63 PPR",
        inner_mm: 42.0,
    },
    PprPipe {
        nominal: "Ø75 PPR",
        inner_mm: 50.0,
    },
    PprPipe {
        nominal: "Ø90 PPR",
        inner_mm: 60.0,
    },
];

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct PipeInput {
    #[serde(default)]
    pub load_kcal_h: Option<f64>,
    #[serde(rename = "load_kW", default)]
    pub load_kw: Option<f64>,
    #[serde(default = "default_dt", alias = "delta_T_c")]
    pub delta_t_c: f64,
    #[serde(default = "default_cp", rename = "cp_kJ_kgC", alias = "cp_kj_kg_c")]
    pub cp_kj_kg_c: f64,
    #[serde(default = "default_rho")]
    pub rho_kg_m3: f64,
    #[serde(default = "default_material")]
    pub pipe_material: String,
    #[serde(default = "default_max_velocity")]
    pub max_velocity_m_s: f64,
}

fn default_dt() -> f64 {
    20.0
}
fn default_cp() -> f64 {
    WATER_CP_EXCEL_KJ_KG_C
}
fn default_rho() -> f64 {
    WATER_RHO_KG_M3
}
fn default_material() -> String {
    "steel".into()
}
fn default_max_velocity() -> f64 {
    0.8
}

#[derive(Debug, Clone, Serialize)]
pub struct PipeCandidate {
    pub nominal: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub dn: Option<u32>,
    pub inner_diameter_mm: f64,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub capacity_kcal_h: Option<f64>,
    pub velocity_m_s: f64,
    pub velocity_ok: bool,
}

#[derive(Debug, Clone, Serialize)]
pub struct PipeOutput {
    pub selected_nominal: String,
    pub selected_inner_diameter_mm: f64,
    pub flow_rate_m3_s: f64,
    pub flow_rate_l_h: f64,
    pub velocity_m_s: f64,
    pub velocity_ok: bool,
    pub rejected_smaller_pipe: Vec<PipeCandidate>,
    pub pipe_material: String,
    pub max_velocity_m_s: f64,
}

/// Debi: V = Q / (cp · ρ · ΔT).
pub fn flow_rate(
    load_kcal_h: Option<f64>,
    load_kw: Option<f64>,
    delta_t_c: f64,
    cp_kj_kg_c: f64,
    rho_kg_m3: f64,
) -> EngineResult<(f64, f64)> {
    if delta_t_c <= 0.0 {
        return Err(EngineError::invalid("Sıcaklık farkı pozitif olmalıdır"));
    }
    let kw = match load_kw {
        Some(value) => value,
        None => match load_kcal_h {
            Some(value) => value * KCAL_H_TO_W / 1000.0,
            None => {
                return Err(EngineError::invalid(
                    "load_kcal_h veya load_kW verilmelidir",
                ))
            }
        },
    };
    if kw < 0.0 {
        return Err(EngineError::invalid("Yük negatif olamaz"));
    }
    let v_m3_s = (kw * 1000.0) / (cp_kj_kg_c * 1000.0 * rho_kg_m3 * delta_t_c);
    Ok((v_m3_s, v_m3_s * 3_600_000.0))
}

/// Hız: v = V / (π d² / 4).
pub fn velocity(flow_m3_s: f64, inner_diameter_mm: f64) -> EngineResult<f64> {
    if inner_diameter_mm <= 0.0 {
        return Err(EngineError::invalid("İç çap pozitif olmalıdır"));
    }
    let area = std::f64::consts::PI * (inner_diameter_mm / 1000.0).powi(2) / 4.0;
    Ok(flow_m3_s / area)
}

/// Yükü karşılayan en küçük boruyu seçer; hız sınırını aşanları reddeder.
pub fn select_pipe(input: &PipeInput) -> EngineResult<PipeOutput> {
    crate::error::ensure_finite(input.delta_t_c, "delta_T_c")?;
    crate::error::ensure_finite(input.max_velocity_m_s, "max_velocity_m_s")?;
    crate::error::ensure_finite(input.cp_kj_kg_c, "cp_kJ_kgC")?;
    crate::error::ensure_finite(input.rho_kg_m3, "rho_kg_m3")?;
    for value in [input.load_kcal_h, input.load_kw].into_iter().flatten() {
        crate::error::ensure_finite(value, "load")?;
    }
    let (flow_m3_s, flow_l_h) = flow_rate(
        input.load_kcal_h,
        input.load_kw,
        input.delta_t_c,
        input.cp_kj_kg_c,
        input.rho_kg_m3,
    )?;
    let material = input.pipe_material.to_lowercase();
    let load_kcal = input
        .load_kcal_h
        .unwrap_or_else(|| input.load_kw.unwrap_or(0.0) * 1000.0 * W_TO_KCAL_H);

    let mut rejected: Vec<PipeCandidate> = Vec::new();
    let mut selected: Option<PipeCandidate> = None;

    if matches!(material.as_str(), "steel" | "celik" | "çelik") {
        for pipe in STEEL_PIPES {
            let w = velocity(flow_m3_s, pipe.inner_mm)?;
            let capacity = pipe.cap_dt20_kcal_h * (input.delta_t_c / 20.0);
            let velocity_ok = w <= input.max_velocity_m_s;
            let ok = capacity >= load_kcal - 1e-9 && velocity_ok;
            let entry = PipeCandidate {
                nominal: pipe.nominal.to_string(),
                dn: Some(pipe.dn),
                inner_diameter_mm: pipe.inner_mm,
                capacity_kcal_h: Some(capacity),
                velocity_m_s: w,
                velocity_ok,
            };
            if ok {
                selected = Some(entry);
                break;
            }
            rejected.push(entry);
        }
    } else {
        for pipe in PPR_PIPES {
            let w = velocity(flow_m3_s, pipe.inner_mm)?;
            let velocity_ok = w <= input.max_velocity_m_s;
            let entry = PipeCandidate {
                nominal: pipe.nominal.to_string(),
                dn: None,
                inner_diameter_mm: pipe.inner_mm,
                capacity_kcal_h: None,
                velocity_m_s: w,
                velocity_ok,
            };
            if velocity_ok {
                selected = Some(entry);
                break;
            }
            rejected.push(entry);
        }
    }

    let selected = match selected {
        Some(pipe) => pipe,
        None => {
            // Hiçbir aday uygun değilse en büyük adayı açıkça "uygun değil" işaretle.
            let mut last = rejected
                .pop()
                .ok_or_else(|| EngineError::invalid("Uygun boru bulunamadı"))?;
            last.velocity_ok = false;
            last
        }
    };

    let display = match selected.dn {
        Some(dn) => format!("{} (DN{})", selected.nominal, dn),
        None => selected.nominal.clone(),
    };

    Ok(PipeOutput {
        selected_nominal: display,
        selected_inner_diameter_mm: selected.inner_diameter_mm,
        flow_rate_m3_s: flow_m3_s,
        flow_rate_l_h: flow_l_h,
        velocity_m_s: selected.velocity_m_s,
        velocity_ok: selected.velocity_ok,
        rejected_smaller_pipe: rejected,
        pipe_material: input.pipe_material.clone(),
        max_velocity_m_s: input.max_velocity_m_s,
    })
}
