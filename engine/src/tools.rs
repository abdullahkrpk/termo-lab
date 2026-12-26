//! Üst düzey API sözleşmesi: JSON giriş/çıkış, proje zinciri ve araç yönlendirici.
//!
//! `calculate_project` M1 -> M2 -> M3 zincirini tek çağrıda yürütür ve
//! `run_tool` hızlı araçları (`/tools/{id}`) tek noktadan dağıtır.

use crate::boiler::{size_boiler, BoilerInput};
use crate::constants::{kcal_to_w, DISCLAIMER};
use crate::data::{self, Settlement};
use crate::error::{ensure_finite, EngineError, EngineResult};
use crate::extra_tools::{heat_pump, natural_gas, ufh, HeatPumpInput, NaturalGasInput, UfhInput};
use crate::heat_loss::{room_heat_loss, RoomHeatLossInput};
use crate::pipe_sizing::{select_pipe, PipeInput};
use crate::pressure_pump::{darcy_weisbach, pump_selection, DarcyInput, PumpInput};
use crate::radiator::{size_radiator, RadiatorInput};
use serde_json::{json, Map, Value};

fn as_f64(map: &Map<String, Value>, key: &str) -> Option<f64> {
    map.get(key).and_then(Value::as_f64)
}

fn as_str<'a>(map: &'a Map<String, Value>, key: &str) -> Option<&'a str> {
    map.get(key).and_then(Value::as_str)
}

fn with_disclaimer(mut value: Value) -> Value {
    if let Value::Object(ref mut map) = value {
        map.entry("disclaimer")
            .or_insert_with(|| Value::String(DISCLAIMER.to_string()));
    }
    value
}

fn subset(object: &Map<String, Value>, keys: &[&str]) -> Value {
    let mut out = Map::new();
    for key in keys {
        if let Some(value) = object.get(*key) {
            out.insert((*key).to_string(), value.clone());
        }
    }
    Value::Object(out)
}

fn parse<T: serde::de::DeserializeOwned>(value: &Value) -> EngineResult<T> {
    serde_json::from_value(value.clone())
        .map_err(|e| EngineError::invalid(format!("Geçersiz istek gövdesi: {e}")))
}

/// Tasarım dış sıcaklığını çözer; 4 şüpheli ilçede ham değer sessizce kullanılmaz.
fn resolve_design_temp(payload: &Map<String, Value>) -> EngineResult<(f64, bool, Vec<Value>)> {
    let mut warnings = Vec::new();
    let settlement_name =
        as_str(payload, "settlementName").or_else(|| as_str(payload, "settlement_name"));
    let explicit = as_f64(payload, "designTempC").or_else(|| as_f64(payload, "design_temp_c"));
    let settlement: Option<Settlement> = settlement_name.and_then(data::settlement);

    let Some(settlement) = settlement else {
        return match explicit {
            Some(value) => Ok((
                value,
                payload
                    .get("windyRegion")
                    .and_then(Value::as_bool)
                    .unwrap_or(false),
                warnings,
            )),
            None => Err(EngineError::invalid(
                "Tasarım dış hava sıcaklığı bulunamadı: yerleşim seçin veya designTempC girin",
            )),
        };
    };

    let requested_windy = payload.get("windyRegion").and_then(Value::as_bool);
    let windy = requested_windy
        .or(settlement.suggested_windy_region)
        .unwrap_or(settlement.windy_region);

    if settlement.is_flagged {
        return match explicit {
            None => {
                let suggested = settlement.suggested_temp_c.ok_or_else(|| {
                    EngineError::invalid(format!(
                        "{} için doğrulanmış öneri değeri yok",
                        settlement.name
                    ))
                })?;
                warnings.push(json!({
                    "code": "FLAGGED_SETTLEMENT",
                    "settlement": settlement.name,
                    "raw_design_temp_c": settlement.design_temp_c,
                    "suggested_temp_c": suggested,
                    "suggested_windy_region": settlement.suggested_windy_region,
                    "message": format!(
                        "{} kaydı doğrulama bekleyen şüpheli Ek-2 verisidir (ham değer {} °C). Hesap, doğrulanmış öneri değeri {} °C ile yapıldı; nihai değer yetkili mühendis onayıyla değiştirilebilir.",
                        settlement.name,
                        settlement.design_temp_c.unwrap_or_default(),
                        suggested
                    ),
                }));
                Ok((suggested, windy, warnings))
            }
            Some(value) => {
                warnings.push(json!({
                    "code": "FLAGGED_SETTLEMENT_OVERRIDE",
                    "settlement": settlement.name,
                    "message": format!(
                        "{} şüpheli Ek-2 kaydıdır; mühendis tarafından manuel sıcaklık ({} °C) kullanıldı.",
                        settlement.name, value
                    ),
                }));
                Ok((value, windy, warnings))
            }
        };
    }

    let value = explicit
        .or(settlement.design_temp_c)
        .ok_or_else(|| EngineError::invalid("Yerleşim için tasarım dış sıcaklığı tanımlı değil"))?;
    Ok((value, windy, warnings))
}

fn normalize_element(mut element: Map<String, Value>, design_temp_c: f64) -> Map<String, Value> {
    if element.get("K_kcal_m2hC").is_none() {
        if let Some(value) = element.get("k_kcal_m2h_c").cloned() {
            element.insert("K_kcal_m2hC".into(), value);
        }
    }
    if element.get("adjacent_temp_c").is_none() {
        if let Some(value) = element.get("adjacentTempC").cloned() {
            element.insert("adjacent_temp_c".into(), value);
        }
    }
    element
        .entry("adjacent_temp_c")
        .or_insert(json!(design_temp_c));
    element.entry("deducted_area_m2").or_insert(json!(0.0));
    element
}

/// M1 -> M2 -> M3 proje hesabı; API `/calculate/project` sözleşmesi.
pub fn calculate_project(payload: &Value) -> EngineResult<Value> {
    let payload = payload
        .as_object()
        .ok_or_else(|| EngineError::invalid("Proje gövdesi bir nesne olmalıdır"))?;
    let (design_temp, windy, warnings) = resolve_design_temp(payload)?;

    let (supply_c, return_c) = {
        let regime = as_str(payload, "regime").unwrap_or("75/65/20");
        let cleaned = regime.replace(' ', "");
        let mut parts = cleaned.split('/');
        let supply = parts
            .next()
            .and_then(|v| v.parse::<f64>().ok())
            .unwrap_or(75.0);
        let ret = parts
            .next()
            .and_then(|v| v.parse::<f64>().ok())
            .unwrap_or(65.0);
        (supply, ret)
    };

    let rooms = payload
        .get("rooms")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default();

    let mut room_results: Vec<Value> = Vec::with_capacity(rooms.len());
    let mut total_kcal = 0.0;

    for room in rooms {
        let room_obj = room
            .as_object()
            .cloned()
            .ok_or_else(|| EngineError::invalid("Mahal bir nesne olmalıdır"))?;

        let indoor = ensure_finite(
            as_f64(&room_obj, "indoorTempC")
                .or_else(|| as_f64(&room_obj, "indoor_temp_c"))
                .unwrap_or(20.0),
            "indoorTempC",
        )?;

        let elements: Vec<Value> = room_obj
            .get("elements")
            .and_then(Value::as_array)
            .map(|list| {
                list.iter()
                    .filter_map(|el| el.as_object().cloned())
                    .map(|el| Value::Object(normalize_element(el, design_temp)))
                    .collect()
            })
            .unwrap_or_default();

        let mut eng_room = Map::new();
        eng_room.insert("indoor_temp_c".into(), json!(indoor));
        eng_room.insert("outdoor_temp_c".into(), json!(design_temp));
        eng_room.insert("windy_region".into(), json!(windy));
        eng_room.insert("elements".into(), Value::Array(elements));
        if let Some(floor_no) = room_obj.get("floorNo").or_else(|| room_obj.get("floor_no")) {
            eng_room.insert("floor_no".into(), floor_no.clone());
        }
        if let Some(total) = payload
            .get("totalFloors")
            .or_else(|| payload.get("total_floors"))
        {
            eng_room.insert("total_floors".into(), total.clone());
        }
        if let Some(orientation) = room_obj.get("orientation") {
            eng_room.insert("orientation".into(), orientation.clone());
        }
        if let Some(mode) = payload
            .get("operationMode")
            .or_else(|| payload.get("operation_mode"))
        {
            eng_room.insert("operation_mode".into(), mode.clone());
        }
        if let Some(exposure) = room_obj
            .get("buildingExposure")
            .or_else(|| payload.get("buildingExposure"))
        {
            eng_room.insert("building_exposure".into(), exposure.clone());
        }
        if let Some(layout) = room_obj
            .get("buildingLayout")
            .or_else(|| payload.get("buildingLayout"))
        {
            eng_room.insert("building_layout".into(), layout.clone());
        }
        if let Some(infiltration) = room_obj.get("infiltration") {
            eng_room.insert("infiltration".into(), infiltration.clone());
        }

        let input: RoomHeatLossInput = parse(&Value::Object(eng_room))?;
        let heat = room_heat_loss(&input)?;
        total_kcal += heat.qh_kcal_h;

        let pref = room_obj
            .get("radiatorPref")
            .or_else(|| room_obj.get("radiator_pref"))
            .and_then(Value::as_object)
            .cloned()
            .unwrap_or_default();
        let radiator = size_radiator(&RadiatorInput {
            heat_loss_w: heat.qh_w,
            radiator_type: as_str(&pref, "type").unwrap_or("22PKKP").to_string(),
            height_mm: pref
                .get("heightMm")
                .or_else(|| pref.get("height_mm"))
                .and_then(Value::as_u64)
                .unwrap_or(600) as u32,
            supply_temp_c: supply_c,
            return_temp_c: return_c,
            room_temp_c: indoor,
            ..RadiatorInput::default()
        })?;

        let mut result = serde_json::to_value(&heat)
            .map_err(|e| EngineError::invalid(format!("Serileştirme hatası: {e}")))?;
        if let Value::Object(ref mut map) = result {
            map.insert(
                "room_id".into(),
                room_obj.get("id").cloned().unwrap_or(Value::Null),
            );
            map.insert(
                "room_name".into(),
                room_obj.get("name").cloned().unwrap_or(Value::Null),
            );
            map.insert(
                "radiator".into(),
                serde_json::to_value(&radiator)
                    .map_err(|e| EngineError::invalid(format!("Serileştirme hatası: {e}")))?,
            );
        }
        room_results.push(result);
    }

    let total_w = kcal_to_w(total_kcal);
    let boiler = size_boiler(&BoilerInput {
        total_heat_loss_kcal_h: total_kcal,
        safety_factor: as_f64(payload, "safetyFactor").unwrap_or(0.10),
        dhw_load_kw: as_f64(payload, "dhwLoadKW").unwrap_or(0.0),
    })?;

    Ok(with_disclaimer(json!({
        "rooms": room_results,
        "total_Qh_kcal_h": total_kcal,
        "total_Qh_W": total_w,
        "total_Qh_kW": total_w / 1000.0,
        "boiler": boiler,
        "warnings": warnings,
        "regime": as_str(payload, "regime").unwrap_or("75/65/20"),
        "calculated_at": chrono_like_now(),
    })))
}

/// `chrono` bağımlılığı eklemeden ISO-8601 benzeri UTC damgası.
fn chrono_like_now() -> String {
    use std::time::{SystemTime, UNIX_EPOCH};
    let secs = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    format!("{secs}")
}

/// Hızlı araç yönlendiricisi: `/tools/{id}` sözleşmesi.
pub fn run_tool(id: &str, payload: &Value) -> EngineResult<Value> {
    let result = match id {
        "radiator" => {
            let input: RadiatorInput = parse(payload)?;
            with_disclaimer(
                serde_json::to_value(size_radiator(&input)?)
                    .map_err(|e| EngineError::invalid(e.to_string()))?,
            )
        }
        "pipe" => {
            let input: PipeInput = parse(payload)?;
            with_disclaimer(
                serde_json::to_value(select_pipe(&input)?)
                    .map_err(|e| EngineError::invalid(e.to_string()))?,
            )
        }
        "boiler" => {
            let input: BoilerInput = parse(payload)?;
            with_disclaimer(
                serde_json::to_value(size_boiler(&input)?)
                    .map_err(|e| EngineError::invalid(e.to_string()))?,
            )
        }
        "ufh" => {
            let input: UfhInput = parse(payload)?;
            with_disclaimer(
                serde_json::to_value(ufh(&input)?)
                    .map_err(|e| EngineError::invalid(e.to_string()))?,
            )
        }
        "heat-pump" => {
            let input: HeatPumpInput = parse(payload)?;
            with_disclaimer(
                serde_json::to_value(heat_pump(&input)?)
                    .map_err(|e| EngineError::invalid(e.to_string()))?,
            )
        }
        "pressure-pump" => {
            // Tek govdede iki ayri sozlesme var; her yapi yalniz kendi alanlarini gorur.
            let object = payload
                .as_object()
                .ok_or_else(|| EngineError::invalid("pressure-pump govdesi nesne olmalidir"))?;
            let mut darcy_input: DarcyInput = parse(&subset(
                object,
                &[
                    "inner_diameter_m",
                    "length_m",
                    "flow_rate_L_s",
                    "flow_rate_l_s",
                    "velocity_m_s",
                    "rho_kg_m3",
                    "kinematic_viscosity_m2_s",
                    "roughness_m",
                    "sum_zeta",
                    "pipe_nominal",
                ],
            ))?;
            let pump_input: PumpInput = parse(&subset(
                object,
                &[
                    "heat_load_W",
                    "supply_temp_c",
                    "return_temp_c",
                    "delta_T_c",
                    "delta_t_c",
                    "critical_head_mSS",
                    "flow_safety_factor",
                    "head_safety_factor",
                ],
            ))?;
            let pump = pump_selection(&pump_input)?;
            // Debi verilmediyse pompa debisinden (m3/h -> L/s) turetilir.
            if darcy_input.flow_rate_l_s.is_none() && darcy_input.velocity_m_s.is_none() {
                darcy_input.flow_rate_l_s = Some(pump.pump_flow_m3_h / 3.6);
            }
            let pressure = darcy_weisbach(&darcy_input)?;
            with_disclaimer(json!({
                "pressure": pressure,
                "pump": pump,
            }))
        }
        "natural-gas" => {
            let input: NaturalGasInput = parse(payload)?;
            with_disclaimer(
                serde_json::to_value(natural_gas(&input)?)
                    .map_err(|e| EngineError::invalid(e.to_string()))?,
            )
        }
        other => {
            return Err(EngineError::new(
                "UNKNOWN_TOOL",
                format!("Bilinmeyen araç: {other}"),
            ))
        }
    };
    Ok(result)
}

/// Yalnızca yapı elemanı katmanlarından K/U hesabı (`/tools/u-value`).
pub fn u_value(payload: &Value) -> EngineResult<Value> {
    let object = payload
        .as_object()
        .ok_or_else(|| EngineError::invalid("Gövde bir nesne olmalıdır"))?;
    let direction = as_str(object, "heat_flow_direction").unwrap_or("horizontal");
    let table = data::table("table_3_3_surface_film")?;
    let rows = table
        .as_array()
        .ok_or_else(|| EngineError::invalid("Çizelge 3.3 eksik"))?;
    let inner_index = if direction == "down" { 1 } else { 0 };
    let r_si = rows
        .get(inner_index)
        .and_then(|row| row.get("R_m2hC_kcal"))
        .and_then(Value::as_f64)
        .ok_or_else(|| EngineError::invalid("Çizelge 3.3 iç yüzey direnci eksik"))?;
    let r_se = rows
        .get(2)
        .and_then(|row| row.get("R_m2hC_kcal"))
        .and_then(Value::as_f64)
        .ok_or_else(|| EngineError::invalid("Çizelge 3.3 dış yüzey direnci eksik"))?;

    let layers: Vec<crate::heat_loss::Layer> = object
        .get("layers")
        .cloned()
        .map(serde_json::from_value)
        .transpose()
        .map_err(|e| EngineError::invalid(format!("Katman listesi geçersiz: {e}")))?
        .unwrap_or_default();

    let result = crate::heat_loss::overall_k(
        &layers,
        r_si,
        r_se,
        as_f64(object, "R_air_m2hC_kcal").unwrap_or(0.0),
    )?;
    let value = |key: &str| result.get(key).cloned().unwrap_or(Value::Null);
    Ok(with_disclaimer(json!({
        "R_si_m2hC_kcal": r_si,
        "R_se_m2hC_kcal": r_se,
        "heat_flow_direction": direction,
        "R_layers_m2hC_kcal": value("R_layers_m2hC_kcal"),
        "R_total_m2hC_kcal": value("R_total_m2hC_kcal"),
        "K_kcal_m2hC": value("K_kcal_m2hC"),
        "U_W_m2K": value("U_W_m2K"),
    })))
}
