//! Fiziksel sabitler ve birim dönüşümleri (v1 motoruyla birebir).

pub const KCAL_H_TO_W: f64 = 1.163;
pub const W_TO_KCAL_H: f64 = 1.0 / 1.163;
pub const KCAL_M2HC_TO_W_M2K: f64 = 1.163;
pub const MSS_TO_PA: f64 = 9806.65;
pub const PA_TO_MSS: f64 = 1.0 / 9806.65;
pub const G: f64 = 9.81;
pub const WATER_CP_KJ_KG_C: f64 = 4.186;
pub const WATER_CP_EXCEL_KJ_KG_C: f64 = 4.2;
pub const WATER_RHO_KG_M3: f64 = 1000.0;
pub const WATER_NU_50C_M2_S: f64 = 5.55e-07;
pub const AIR_CP_KCAL_KG_C: f64 = 0.24;
pub const STEEL_ROUGHNESS_M: f64 = 0.0001;
pub const PPR_PEX_ROUGHNESS_M: f64 = 0.000007;
pub const LAMINAR_RE_MAX: f64 = 2300.0;
pub const RENOUARD_COEFF_LOW_P: f64 = 23200.0;
pub const NATURAL_GAS_VELOCITY_COEFF: f64 = 353.68;

pub const DISCLAIMER: &str =
    "Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.";

pub fn kcal_to_w(value: f64) -> f64 {
    value * KCAL_H_TO_W
}

pub fn w_to_kcal(value: f64) -> f64 {
    value * W_TO_KCAL_H
}

pub fn kcal_h_to_kw(value: f64) -> f64 {
    value * KCAL_H_TO_W / 1000.0
}

pub fn kw_to_kcal_h(value: f64) -> f64 {
    value * 1000.0 * W_TO_KCAL_H
}

/// Dört şüpheli Ek-2 ilçesi; ham değerle sessiz hesap engellenir.
pub const FLAGGED_DISTRICTS: [&str; 4] = ["Kahta", "Bozcaada", "Kuşadası", "Yunak"];

pub fn is_flagged_district(name: &str) -> bool {
    FLAGGED_DISTRICTS
        .iter()
        .any(|d| crate::data::normalize_tr(d) == crate::data::normalize_tr(name))
}
