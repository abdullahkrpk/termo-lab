//! M1 - Isı kaybı hesabı (TS 2164 / DIN 4701).

use crate::constants::{AIR_CP_KCAL_KG_C, KCAL_M2HC_TO_W_M2K};
use crate::data;
use crate::error::{EngineError, EngineResult};
use serde::{Deserialize, Serialize};
use serde_json::Value;

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Layer {
    pub thickness_m: f64,
    #[serde(rename = "lambda_kcal_mhC")]
    pub lambda_kcal_mh_c: f64,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ElementInput {
    #[serde(default)]
    pub symbol: Option<String>,
    #[serde(default)]
    pub orientation: Option<String>,
    pub gross_area_m2: f64,
    #[serde(default)]
    pub deducted_area_m2: f64,
    #[serde(rename = "K_kcal_m2hC", alias = "k_kcal_m2h_c")]
    pub k_kcal_m2h_c: f64,
    #[serde(default)]
    pub adjacent_temp_c: Option<f64>,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct InfiltrationInput {
    #[serde(default)]
    pub a: Option<f64>,
    #[serde(rename = "L_m", default)]
    pub l_m: Option<f64>,
    #[serde(default, rename = "W")]
    pub w_ratio: Option<f64>,
    #[serde(default)]
    pub window_area_m2: Option<f64>,
    #[serde(default, rename = "R")]
    pub r_factor: Option<f64>,
    #[serde(default, rename = "H")]
    pub h_factor: Option<f64>,
    #[serde(default, rename = "Ze")]
    pub ze: Option<f64>,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ShopInput {
    #[serde(default)]
    pub n_1_h: Option<f64>,
    #[serde(default)]
    pub gamma_kg_m3: Option<f64>,
    #[serde(default)]
    pub cp_kcal_kg_c: Option<f64>,
    pub volume_m3: f64,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct RoomHeatLossInput {
    pub indoor_temp_c: f64,
    pub outdoor_temp_c: f64,
    #[serde(default)]
    pub total_enclosing_area_m2: Option<f64>,
    #[serde(default)]
    pub operation_mode: Option<u8>,
    #[serde(default)]
    pub total_floors: Option<u32>,
    #[serde(default)]
    pub floor_no: Option<u32>,
    #[serde(default)]
    pub orientation: Option<String>,
    #[serde(default)]
    pub windy_region: bool,
    #[serde(default)]
    pub building_exposure: Option<String>,
    #[serde(default)]
    pub building_layout: Option<String>,
    #[serde(rename = "ZD_percent", alias = "zd_percent", default)]
    pub zd_percent: Option<i32>,
    #[serde(rename = "ZW_percent", alias = "zw_percent", default)]
    pub zw_percent: Option<i32>,
    #[serde(rename = "ZH_percent", alias = "zh_percent", default)]
    pub zh_percent: Option<i32>,
    #[serde(default)]
    pub elements: Vec<ElementInput>,
    #[serde(default)]
    pub infiltration: Option<InfiltrationInput>,
    #[serde(default)]
    pub shop_infiltration: Option<ShopInput>,
}

#[derive(Debug, Clone, Serialize)]
pub struct ElementResult {
    pub symbol: Option<String>,
    pub orientation: Option<String>,
    pub gross_area_m2: f64,
    pub deducted_area_m2: f64,
    pub net_area_m2: f64,
    #[serde(rename = "K_kcal_m2hC")]
    pub k_kcal_m2h_c: f64,
    #[serde(rename = "delta_T_C")]
    pub delta_t_c: f64,
    #[serde(rename = "Q0_kcal_h")]
    pub q0_kcal_h: f64,
}

#[derive(Debug, Clone, Serialize)]
pub struct RoomHeatLossOutput {
    #[serde(rename = "Q0_kcal_h")]
    pub q0_kcal_h: f64,
    #[serde(rename = "A_top_m2")]
    pub a_top_m2: f64,
    #[serde(rename = "D_kcal_m2hC")]
    pub d_kcal_m2h_c: f64,
    #[serde(rename = "ZD_percent")]
    pub zd_percent: i32,
    #[serde(rename = "ZW_percent")]
    pub zw_percent: i32,
    #[serde(rename = "ZH_percent")]
    pub zh_percent: i32,
    #[serde(rename = "Z_factor")]
    pub z_factor: f64,
    #[serde(rename = "Qi_kcal_h")]
    pub qi_kcal_h: f64,
    #[serde(rename = "Qs_kcal_h")]
    pub qs_kcal_h: f64,
    #[serde(rename = "Qh_kcal_h")]
    pub qh_kcal_h: f64,
    #[serde(rename = "Qh_W")]
    pub qh_w: f64,
    #[serde(rename = "Qh_kW")]
    pub qh_kw: f64,
    pub elements: Vec<ElementResult>,
}

/// Tabloda doğrusal enterpolasyon; aralık dışında kenetler. Ekstrapolasyon yok.
pub fn interpolate_clamped(xs: &[f64], ys: &[f64], x: f64) -> EngineResult<(f64, bool)> {
    if xs.len() != ys.len() || xs.len() < 2 {
        return Err(EngineError::invalid(
            "Enterpolasyon için en az iki eşit uzunlukta nokta gerekir",
        ));
    }
    let mut pairs: Vec<(f64, f64)> = xs.iter().copied().zip(ys.iter().copied()).collect();
    pairs.sort_by(|a, b| a.0.partial_cmp(&b.0).unwrap_or(std::cmp::Ordering::Equal));
    let first = pairs[0];
    let last = pairs[pairs.len() - 1];
    if x <= first.0 {
        return Ok((first.1, x < first.0));
    }
    if x >= last.0 {
        return Ok((last.1, x > last.0));
    }
    for pair in pairs.windows(2) {
        let (x0, y0) = pair[0];
        let (x1, y1) = pair[1];
        if x0 <= x && x <= x1 {
            let span = x1 - x0;
            let t = if span == 0.0 { 0.0 } else { (x - x0) / span };
            return Ok((y0 + t * (y1 - y0), false));
        }
    }
    Ok((last.1, true))
}

/// Çizelge 3.6: ısıtılmayan hacim / toprak için ara sıcaklık.
pub fn unheated_space_temp(space_type: &str, outdoor_temp_c: f64) -> EngineResult<(f64, bool)> {
    let table = data::table("table_3_6_unheated_spaces_C")?;
    let xs: Vec<f64> = table
        .get("outside_temps_C")
        .and_then(Value::as_array)
        .ok_or_else(|| EngineError::invalid("Çizelge 3.6 dış sıcaklıkları eksik"))?
        .iter()
        .filter_map(Value::as_f64)
        .collect();
    let ys: Vec<f64> = table
        .get(space_type)
        .and_then(Value::as_array)
        .ok_or_else(|| {
            EngineError::invalid(format!("Geçersiz ısıtılmayan hacim türü: {space_type}"))
        })?
        .iter()
        .filter_map(Value::as_f64)
        .collect();
    interpolate_clamped(&xs, &ys, outdoor_temp_c)
}

/// Net alan = brüt - boşluk. Brüt <= boşluk ise açık doğrulama hatası.
pub fn net_area(gross_area_m2: f64, deducted_area_m2: f64) -> EngineResult<f64> {
    if gross_area_m2 < 0.0 || deducted_area_m2 < 0.0 {
        return Err(EngineError::invalid_net_area(
            "Alan değerleri negatif olamaz",
        ));
    }
    if gross_area_m2 <= deducted_area_m2 {
        return Err(EngineError::invalid_net_area(format!(
            "Net alan geçersiz: brüt {gross_area_m2} m² <= boşluk {deducted_area_m2} m²"
        )));
    }
    Ok(gross_area_m2 - deducted_area_m2)
}

/// Çok katmanlı yapı elemanı için toplam K ve U.
pub fn validate_layers(layers: &[Layer]) -> EngineResult<()> {
    for layer in layers {
        crate::error::ensure_finite(layer.thickness_m, "thickness_m")?;
        crate::error::ensure_finite(layer.lambda_kcal_mh_c, "lambda_kcal_mhC")?;
    }
    Ok(())
}

pub fn overall_k(layers: &[Layer], r_si: f64, r_se: f64, r_air: f64) -> EngineResult<Value> {
    validate_layers(layers)?;
    let r_si = crate::error::ensure_finite(r_si, "R_si_m2hC_kcal")?;
    let r_se = crate::error::ensure_finite(r_se, "R_se_m2hC_kcal")?;
    let r_air = crate::error::ensure_finite(r_air, "R_air_m2hC_kcal")?;
    if r_si < 0.0 || r_se < 0.0 || r_air < 0.0 {
        return Err(EngineError::invalid("Yüzey dirençleri negatif olamaz"));
    }
    let mut r_layers = 0.0;
    for layer in layers {
        if layer.thickness_m < 0.0 {
            return Err(EngineError::invalid("Katman kalınlığı negatif olamaz"));
        }
        if layer.lambda_kcal_mh_c <= 0.0 {
            return Err(EngineError::invalid(
                "Isı iletkenlik katsayısı (λ) pozitif olmalıdır",
            ));
        }
        r_layers += layer.thickness_m / layer.lambda_kcal_mh_c;
    }
    let r_total = r_si + r_layers + r_air + r_se;
    if r_total <= 0.0 {
        return Err(EngineError::invalid("Toplam ısıl direnç pozitif olmalıdır"));
    }
    let k = 1.0 / r_total;
    Ok(serde_json::json!({
        "R_layers_m2hC_kcal": r_layers,
        "R_total_m2hC_kcal": r_total,
        "K_kcal_m2hC": k,
        "U_W_m2K": k * KCAL_M2HC_TO_W_M2K,
    }))
}

/// Çizelge 3.8: D değerine ve işletme moduna göre birleşik artırım.
pub fn zd_percent(d_value: f64, operation_mode: u8) -> EngineResult<i32> {
    let table = data::table("table_3_8_ZD_percent")?;
    let key = match operation_mode {
        2 => "mode_2_10h_off",
        3 => "mode_3_14h_off",
        _ => "mode_1_continuous",
    };
    let values = table
        .get(key)
        .and_then(Value::as_array)
        .ok_or_else(|| EngineError::invalid("Çizelge 3.8 eksik"))?;
    let index = if d_value < 0.30 {
        0
    } else if d_value < 0.70 {
        1
    } else if d_value < 1.50 {
        2
    } else {
        3
    };
    values
        .get(index)
        .and_then(Value::as_i64)
        .map(|v| v as i32)
        .ok_or_else(|| EngineError::invalid("Çizelge 3.8 değeri eksik"))
}

/// Çizelge 3.9: kat sayısı ve kat numarasına göre kat yükseklik artırımı.
pub fn zw_percent(total_floors: Option<u32>, floor_no: Option<u32>) -> EngineResult<i32> {
    let (Some(total), Some(floor)) = (total_floors, floor_no) else {
        return Ok(0);
    };
    if total == 0 || floor == 0 {
        return Ok(0);
    }
    let table = data::table("table_3_9_ZW_percent")?;
    let key = total.clamp(4, 15).to_string();
    let Some(row) = table.get(&key).and_then(Value::as_object) else {
        return Ok(0);
    };
    for (percent, floors) in row {
        let contains = floors
            .as_array()
            .map(|list| list.iter().any(|v| v.as_u64() == Some(floor as u64)))
            .unwrap_or(false);
        if contains {
            return Ok(percent.parse().unwrap_or(0));
        }
    }
    Ok(0)
}

/// Çizelge 3.10: yön artırımı.
pub fn zh_percent(orientation: Option<&str>) -> EngineResult<i32> {
    let Some(orientation) = orientation.filter(|s| !s.is_empty()) else {
        return Ok(0);
    };
    let table = data::table("table_3_10_ZH_percent")?;
    Ok(table
        .get(orientation.to_uppercase())
        .and_then(Value::as_i64)
        .unwrap_or(0) as i32)
}

/// Çizelge 3.14: bina durum katsayısı H.
pub fn h_factor(
    windy_region: bool,
    building_exposure: &str,
    building_layout: &str,
) -> EngineResult<f64> {
    let table = data::table("table_3_14_H_factor")?;
    let region = if windy_region {
        "windy_region"
    } else {
        "normal_region"
    };
    let exposure = match building_exposure.to_lowercase().as_str() {
        "mahfuz" => "mahfuz",
        "cok_serbest" | "çok serbest" | "çok_serbest" => "cok_serbest",
        _ => "serbest",
    };
    let layout = match building_layout.to_lowercase().as_str() {
        "bitisik" | "bitişik" => "bitisik",
        _ => "ayrik",
    };
    table
        .get(region)
        .and_then(|v| v.get(exposure))
        .and_then(|v| v.get(layout))
        .and_then(Value::as_f64)
        .ok_or_else(|| EngineError::invalid("Çizelge 3.14 bina durum katsayısı eksik"))
}

/// Açılan kanat çevre uzunluğu L = W * A [m] (Çizelge 3.12).
pub fn crack_length(w_ratio: f64, window_area_m2: f64) -> f64 {
    w_ratio * window_area_m2
}

/// Pencere/kapı aralığı sızıntısı: Qs = a·L·R·H·ΔT·Ze [kcal/h].
pub fn infiltration_window(a: f64, l: f64, r: f64, h: f64, delta_t: f64, ze: f64) -> f64 {
    a * l * r * h * delta_t * ze
}

/// Doğrudan dışa açılan dükkan/mağaza hava değişimi kaybı.
pub fn shop_infiltration(n: f64, gamma: f64, cp: f64, delta_t: f64, volume: f64) -> (f64, f64) {
    let qs = n * gamma * cp * delta_t * volume;
    (qs, qs * crate::constants::KCAL_H_TO_W)
}

fn element_loss(element: &ElementInput, indoor_temp_c: f64) -> EngineResult<ElementResult> {
    let net = net_area(element.gross_area_m2, element.deducted_area_m2)?;
    let adjacent = element
        .adjacent_temp_c
        .ok_or_else(|| EngineError::invalid("Yapı elemanı için adjacent_temp_c zorunludur"))?;
    let delta_t = indoor_temp_c - adjacent;
    Ok(ElementResult {
        symbol: element.symbol.clone(),
        orientation: element.orientation.clone(),
        gross_area_m2: element.gross_area_m2,
        deducted_area_m2: element.deducted_area_m2,
        net_area_m2: net,
        k_kcal_m2h_c: element.k_kcal_m2h_c,
        delta_t_c: delta_t,
        q0_kcal_h: net * element.k_kcal_m2h_c * delta_t,
    })
}

/// Tek mahal ısı kaybı: Q0, D, ZD/ZW/ZH, Z, Qi, Qs, Qh.
pub fn room_heat_loss(input: &RoomHeatLossInput) -> EngineResult<RoomHeatLossOutput> {
    let indoor = crate::error::ensure_finite(input.indoor_temp_c, "indoor_temp_c")?;
    let outdoor = crate::error::ensure_finite(input.outdoor_temp_c, "outdoor_temp_c")?;
    for element in &input.elements {
        crate::error::ensure_finite(element.gross_area_m2, "gross_area_m2")?;
        crate::error::ensure_finite(element.deducted_area_m2, "deducted_area_m2")?;
        crate::error::ensure_finite(element.k_kcal_m2h_c, "K_kcal_m2hC")?;
        if let Some(adjacent) = element.adjacent_temp_c {
            crate::error::ensure_finite(adjacent, "adjacent_temp_c")?;
        }
    }
    let delta_t = indoor - outdoor;
    if delta_t < 0.0 {
        return Err(EngineError::invalid(
            "İç sıcaklık dış sıcaklıktan küçük olamaz",
        ));
    }

    let mut elements = Vec::with_capacity(input.elements.len());
    for element in &input.elements {
        elements.push(element_loss(element, input.indoor_temp_c)?);
    }
    let q0: f64 = elements.iter().map(|e| e.q0_kcal_h).sum();
    let gross_sum: f64 = elements.iter().map(|e| e.gross_area_m2).sum();
    let a_top = match input.total_enclosing_area_m2 {
        Some(area) if area > 0.0 => area,
        _ => gross_sum,
    };

    let mut d_value = 0.0;
    if a_top > 0.0 && delta_t > 0.0 {
        d_value = q0 / (a_top * delta_t);
    }

    let zd = match input.zd_percent {
        Some(value) => value,
        None => zd_percent(d_value, input.operation_mode.unwrap_or(1))?,
    };
    let zw = match input.zw_percent {
        Some(value) => value,
        None => zw_percent(input.total_floors, input.floor_no)?,
    };
    let zh = match input.zh_percent {
        Some(value) => value,
        None => zh_percent(input.orientation.as_deref())?,
    };
    let z_factor = 1.0 + (zd + zw + zh) as f64 / 100.0;
    let qi = q0 * z_factor;

    let mut qs = 0.0;
    if let Some(infiltration) = &input.infiltration {
        let h = match infiltration.h_factor {
            Some(value) => value,
            None => h_factor(
                input.windy_region,
                input.building_exposure.as_deref().unwrap_or("serbest"),
                input.building_layout.as_deref().unwrap_or("ayrik"),
            )?,
        };
        let length = match infiltration.l_m {
            Some(value) => value,
            None => crack_length(
                infiltration.w_ratio.unwrap_or(4.1),
                infiltration.window_area_m2.unwrap_or(0.0),
            ),
        };
        qs = infiltration_window(
            infiltration.a.unwrap_or(2.0),
            length,
            infiltration.r_factor.unwrap_or(0.9),
            h,
            delta_t,
            infiltration.ze.unwrap_or(1.0),
        );
    } else if let Some(shop) = &input.shop_infiltration {
        qs = shop_infiltration(
            shop.n_1_h.unwrap_or(1.0),
            shop.gamma_kg_m3.unwrap_or(1.2),
            shop.cp_kcal_kg_c.unwrap_or(AIR_CP_KCAL_KG_C),
            delta_t,
            shop.volume_m3,
        )
        .0;
    }

    let qh = qi + qs;
    let qh_w = qh * crate::constants::KCAL_H_TO_W;
    Ok(RoomHeatLossOutput {
        q0_kcal_h: q0,
        a_top_m2: a_top,
        d_kcal_m2h_c: d_value,
        zd_percent: zd,
        zw_percent: zw,
        zh_percent: zh,
        z_factor,
        qi_kcal_h: qi,
        qs_kcal_h: qs,
        qh_kcal_h: qh,
        qh_w,
        qh_kw: qh_w / 1000.0,
        elements,
    })
}
