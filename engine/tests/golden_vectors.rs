//! `data/golden_test_vectors.json` içindeki 16 vektörün Rust doğrulaması.
//!
//! Toleranslar vektör dosyasındaki `rel_tol` / `abs_tol` değerlerindendir.

use isi_kaybi_engine::boiler::{size_boiler, BoilerInput};
use isi_kaybi_engine::extra_tools::{
    heat_pump, natural_gas, ufh, HeatPumpInput, NaturalGasInput, UfhInput,
};
use isi_kaybi_engine::heat_loss::{
    interpolate_clamped, net_area, overall_k, room_heat_loss, shop_infiltration, Layer,
    RoomHeatLossInput,
};
use isi_kaybi_engine::pipe_sizing::{select_pipe, PipeInput};
use isi_kaybi_engine::pressure_pump::{darcy_weisbach, pump_selection, DarcyInput, PumpInput};
use isi_kaybi_engine::radiator::{size_radiator, RadiatorInput};
use serde_json::Value;

fn vectors() -> Vec<Value> {
    let text = include_str!("../../../data/golden_test_vectors.json");
    let root: Value = serde_json::from_str(text).expect("altın vektör dosyası geçersiz");
    root.get("vectors")
        .and_then(Value::as_array)
        .cloned()
        .unwrap_or_default()
}

fn vector(id: &str) -> Value {
    vectors()
        .into_iter()
        .find(|v| v.get("id").and_then(Value::as_str) == Some(id))
        .unwrap_or_else(|| panic!("vektör bulunamadı: {id}"))
}

fn inputs(id: &str) -> Value {
    vector(id).get("inputs").cloned().unwrap_or(Value::Null)
}

fn expected(id: &str) -> Value {
    vector(id).get("expected").cloned().unwrap_or(Value::Null)
}

fn f(value: &Value) -> f64 {
    value
        .as_f64()
        .unwrap_or_else(|| panic!("sayı bekleniyordu: {value}"))
}

/// Altın vektör dosyasındaki açıklayıcı meta alanları (ör. `material_code`,
/// `frame`, `pipe_nominal`) motor şemasının parçası değildir; API sözleşmesi
/// `deny_unknown_fields` ile bunları reddeder. Test yüklemesinde ayıklanır.
fn strip_meta(value: &Value, keys: &[&str]) -> Value {
    match value {
        Value::Object(map) => Value::Object(
            map.iter()
                .filter(|(key, _)| !keys.contains(&key.as_str()))
                .map(|(key, item)| (key.clone(), strip_meta(item, keys)))
                .collect(),
        ),
        Value::Array(items) => {
            Value::Array(items.iter().map(|item| strip_meta(item, keys)).collect())
        }
        other => other.clone(),
    }
}

/// `rel_tol` ve `abs_tol` vektör dosyasındaki değerlerle karşılaştırır.
fn close(actual: f64, want: f64, rel: f64, abs: f64) {
    let tolerance = (rel * want.abs()).max(abs);
    assert!(
        (actual - want).abs() <= tolerance,
        "beklenen {want}, bulunan {actual}, tolerans {tolerance}"
    );
}

fn close_default(actual: f64, want: f64) {
    close(actual, want, 0.001, 0.001);
}

#[test]
fn vector_count_is_sixteen() {
    assert_eq!(vectors().len(), 16, "16 altın vektör beklenir");
}

#[test]
fn gtv_m1_01_multilayer_u_value() {
    let input = inputs("GTV-M1-01");
    let want = expected("GTV-M1-01");
    let layers: Vec<Layer> =
        serde_json::from_value(strip_meta(&input["layers"], &["material_code", "name"])).unwrap();
    let result = overall_k(
        &layers,
        f(&input["R_si_m2hC_kcal"]),
        f(&input["R_se_m2hC_kcal"]),
        f(&input["R_air_m2hC_kcal"]),
    )
    .unwrap();
    close_default(
        f(&result["R_layers_m2hC_kcal"]),
        f(&want["R_layers_m2hC_kcal"]),
    );
    close_default(
        f(&result["R_total_m2hC_kcal"]),
        f(&want["R_total_m2hC_kcal"]),
    );
    close_default(f(&result["K_kcal_m2hC"]), f(&want["K_kcal_m2hC"]));
    close_default(f(&result["U_W_m2K"]), f(&want["U_W_m2K"]));
}

#[test]
fn gtv_m1_02_room_heat_loss() {
    let input: RoomHeatLossInput =
        serde_json::from_value(strip_meta(&inputs("GTV-M1-02"), &["frame", "settlement"])).unwrap();
    let want = expected("GTV-M1-02");
    let result = room_heat_loss(&input).unwrap();
    close(result.q0_kcal_h, f(&want["Q0_kcal_h"]), 0.001, 0.5);
    close(result.d_kcal_m2h_c, f(&want["D_kcal_m2hC"]), 0.001, 0.001);
    close_default(result.z_factor, f(&want["Z_factor"]));
    close(result.qi_kcal_h, f(&want["Qi_kcal_h"]), 0.001, 0.5);
    close(result.qs_kcal_h, f(&want["Qs_kcal_h"]), 0.001, 0.5);
    close(result.qh_kcal_h, f(&want["Qh_kcal_h"]), 0.001, 0.5);
    close(result.qh_w, f(&want["Qh_W"]), 0.001, 0.5);
    close(result.qh_kw, f(&want["Qh_kW"]), 0.001, 0.005);
}

#[test]
fn gtv_m1_03_interpolation_clamping() {
    let input = inputs("GTV-M1-03");
    let want = expected("GTV-M1-03");

    let interpolated = &input["case_interpolated"];
    let table = isi_kaybi_engine::data::table("table_3_6_unheated_spaces_C").unwrap();
    let xs: Vec<f64> = table["outside_temps_C"]
        .as_array()
        .unwrap()
        .iter()
        .map(f)
        .collect();
    let attic: Vec<f64> = table["attic_K_lt_2"]
        .as_array()
        .unwrap()
        .iter()
        .map(f)
        .collect();
    let soil: Vec<f64> = table["soil_under_floor"]
        .as_array()
        .unwrap()
        .iter()
        .map(f)
        .collect();

    let (attic_value, clamped) =
        interpolate_clamped(&xs, &attic, f(&interpolated["outdoor_temp_c"])).unwrap();
    let (soil_value, _) =
        interpolate_clamped(&xs, &soil, f(&interpolated["outdoor_temp_c"])).unwrap();
    close(
        attic_value,
        f(&want["case_interpolated"]["attic_K_lt_2_C"]),
        0.001,
        0.001,
    );
    close(
        soil_value,
        f(&want["case_interpolated"]["soil_under_floor_C"]),
        0.001,
        0.001,
    );
    assert!(!clamped);

    let (clamped_value, is_clamped) =
        interpolate_clamped(&xs, &attic, f(&input["case_clamped"]["outdoor_temp_c"])).unwrap();
    close(
        clamped_value,
        f(&want["case_clamped"]["attic_K_lt_2_C"]),
        0.001,
        0.001,
    );
    assert!(is_clamped, "aralık dışı değer kenetlenmeli");
}

#[test]
fn gtv_m1_04_negative_net_area_and_shop() {
    let input = inputs("GTV-M1-04");
    let want = expected("GTV-M1-04");
    let negative = &input["negative_wall_case"];
    let error = net_area(
        f(&negative["gross_area_m2"]),
        f(&negative["deducted_area_m2"]),
    )
    .expect_err("negatif net alan hata vermeli");
    assert_eq!(error.error_code, "INVALID_NET_AREA");
    assert_eq!(error.http_status, 422);

    let shop = &input["shop_infiltration_case"];
    let delta_t = f(&shop["indoor_temp_c"]) - f(&shop["outdoor_temp_c"]);
    let (kcal, watts) = shop_infiltration(
        f(&shop["n_1_h"]),
        f(&shop["gamma_kg_m3"]),
        f(&shop["cp_kcal_kgC"]),
        delta_t,
        f(&shop["volume_m3"]),
    );
    close(
        kcal,
        f(&want["shop_infiltration_case"]["Qs_kcal_h"]),
        0.001,
        0.5,
    );
    close(
        watts,
        f(&want["shop_infiltration_case"]["Qs_W"]),
        0.001,
        0.5,
    );
}

#[test]
fn gtv_m2_01_radiator_standard() {
    let input: RadiatorInput = serde_json::from_value(inputs("GTV-M2-01")).unwrap();
    let want = expected("GTV-M2-01");
    let result = size_radiator(&input).unwrap();
    close_default(result.dt_mean_c, f(&want["dt_mean_c"]));
    close_default(result.correction_factor, f(&want["correction_factor"]));
    close_default(result.q_regime_w_per_m, f(&want["q_regime_W_per_m"]));
    assert_eq!(
        result.piece_count as u64,
        want["piece_count"].as_u64().unwrap()
    );
    assert_eq!(
        result.piece_length_mm as u64,
        want["piece_length_mm"].as_u64().unwrap()
    );
    assert_eq!(
        result.total_length_mm as u64,
        want["total_length_mm"].as_u64().unwrap()
    );
    close_default(
        result.installed_capacity_w,
        f(&want["installed_capacity_W"]),
    );
    assert_eq!(
        result.bom.radiator_valves as u64,
        want["bom"]["radiator_valves"].as_u64().unwrap()
    );
    assert_eq!(
        result.bom.wall_brackets as u64,
        want["bom"]["wall_brackets"].as_u64().unwrap()
    );
}

#[test]
fn gtv_m2_02_radiator_split_bom() {
    let input: RadiatorInput = serde_json::from_value(inputs("GTV-M2-02")).unwrap();
    let want = expected("GTV-M2-02");
    let result = size_radiator(&input).unwrap();
    assert_eq!(
        result.piece_count as u64,
        want["piece_count"].as_u64().unwrap()
    );
    assert_eq!(
        result.piece_length_mm as u64,
        want["piece_length_mm"].as_u64().unwrap()
    );
    assert_eq!(
        result.total_length_mm as u64,
        want["total_length_mm"].as_u64().unwrap()
    );
    assert_eq!(result.bom.radiator_valves as u64, 2);
    assert_eq!(result.bom.lockshield_valves as u64, 2);
    assert_eq!(result.bom.air_vent_plug_sets as u64, 2);
    assert_eq!(result.bom.wall_brackets as u64, 4);
    close_default(
        result.installed_capacity_w,
        f(&want["installed_capacity_W"]),
    );
}

#[test]
fn gtv_m3_boilers() {
    for id in ["GTV-M3-01", "GTV-M3-02"] {
        let input: BoilerInput = serde_json::from_value(inputs(id)).unwrap();
        let want = expected(id);
        let result = size_boiler(&input).unwrap();
        close(
            result.total_heat_loss_kw,
            f(&want["total_heat_loss_kW"]),
            0.001,
            0.001,
        );
        close(
            result.required_capacity_kw,
            f(&want["required_capacity_kW"]),
            0.001,
            0.001,
        );
        close(
            result.required_capacity_kcal_h,
            f(&want["required_capacity_kcal_h"]),
            0.001,
            0.5,
        );
        assert_eq!(
            result.recommended_standard_kw as u64,
            want["recommended_standard_kW"].as_u64().unwrap()
        );
    }
}

#[test]
fn gtv_m4_pipe_sizing() {
    let steel_input: PipeInput = serde_json::from_value(inputs("GTV-M4-01")).unwrap();
    let steel_want = expected("GTV-M4-01");
    let steel = select_pipe(&steel_input).unwrap();
    assert_eq!(
        steel.selected_nominal,
        steel_want["selected_nominal"].as_str().unwrap()
    );
    close(
        steel.flow_rate_m3_s,
        f(&steel_want["flow_rate_m3_s"]),
        0.0001,
        1e-12,
    );
    close(
        steel.velocity_m_s,
        f(&steel_want["velocity_m_s"]),
        0.0001,
        1e-9,
    );
    assert!(steel.velocity_ok);

    let ppr_input: PipeInput = serde_json::from_value(inputs("GTV-M4-02")).unwrap();
    let ppr_want = expected("GTV-M4-02");
    let ppr = select_pipe(&ppr_input).unwrap();
    assert_eq!(
        ppr.selected_nominal,
        ppr_want["selected_nominal"].as_str().unwrap()
    );
    close_default(ppr.velocity_m_s, f(&ppr_want["velocity_m_s"]));
    assert!(ppr.velocity_ok);
    let want_rejected = &ppr_want["rejected_smaller_pipe"];
    let rejected = ppr
        .rejected_smaller_pipe
        .iter()
        .find(|p| p.nominal == want_rejected["nominal"].as_str().unwrap())
        .expect("vektördeki reddedilen boru listede olmalı");
    close_default(rejected.velocity_m_s, f(&want_rejected["velocity_m_s"]));
    assert!(!rejected.velocity_ok);
}

#[test]
fn gtv_m5_01_darcy_turbulent() {
    let input: DarcyInput = serde_json::from_value(inputs("GTV-M5-01")).unwrap();
    let want = expected("GTV-M5-01");
    let result = darcy_weisbach(&input).unwrap();
    close(result.velocity_m_s, f(&want["velocity_m_s"]), 0.0001, 1e-9);
    close(result.reynolds, f(&want["reynolds"]), 0.0001, 1e-6);
    assert_eq!(result.flow_regime, "turbulent");
    close(
        result.friction_factor_swamee_jain,
        f(&want["friction_factor_swamee_jain"]),
        0.0005,
        1e-9,
    );
    close_default(result.dp_friction_pa, f(&want["dp_friction_Pa"]));
    close_default(result.dp_local_pa, f(&want["dp_local_Pa"]));
    close_default(result.dp_total_pa, f(&want["dp_total_Pa"]));
    close_default(result.head_loss_mss, f(&want["head_loss_mSS"]));
}

#[test]
fn gtv_m5_02_pump_selection() {
    let input: PumpInput = serde_json::from_value(inputs("GTV-M5-02")).unwrap();
    let want = expected("GTV-M5-02");
    let result = pump_selection(&input).unwrap();
    close_default(result.design_flow_m3_h, f(&want["design_flow_m3_h"]));
    close_default(result.pump_flow_m3_h, f(&want["pump_flow_m3_h"]));
    close_default(result.pump_head_mss, f(&want["pump_head_mSS"]));
    close_default(
        result.recommended_pump_head_mss,
        f(&want["recommended_pump_head_mSS"]),
    );
}

#[test]
fn gtv_m5_03_zero_and_laminar() {
    let input = inputs("GTV-M5-03");
    let want = expected("GTV-M5-03");

    let zero_input: DarcyInput = serde_json::from_value(input["zero_flow_case"].clone()).unwrap();
    let zero = darcy_weisbach(&zero_input).unwrap();
    assert_eq!(zero.flow_regime, "zero");
    assert_eq!(zero.reynolds, 0.0);
    assert_eq!(zero.dp_friction_pa, 0.0);
    assert_eq!(zero.dp_local_pa, 0.0);
    assert_eq!(zero.dp_total_pa, 0.0);
    assert_eq!(zero.head_loss_mss, 0.0);

    let laminar_input: DarcyInput = serde_json::from_value(input["laminar_case"].clone()).unwrap();
    let laminar = darcy_weisbach(&laminar_input).unwrap();
    assert_eq!(laminar.flow_regime, "laminar");
    close(
        laminar.reynolds,
        f(&want["laminar_case"]["reynolds"]),
        0.0001,
        1e-6,
    );
    close(
        laminar.friction_factor,
        f(&want["laminar_case"]["friction_factor"]),
        0.001,
        1e-9,
    );
    close(
        laminar.dp_friction_pa,
        f(&want["laminar_case"]["dp_friction_Pa"]),
        0.001,
        0.5,
    );
}

#[test]
fn gtv_m6_01_ufh() {
    let input: UfhInput = serde_json::from_value(inputs("GTV-M6-01")).unwrap();
    let want = expected("GTV-M6-01");
    let result = ufh(&input).unwrap();
    close_default(result.pipe_m_per_m2, f(&want["pipe_m_per_m2"]));
    close_default(result.total_pipe_length_m, f(&want["total_pipe_length_m"]));
    assert_eq!(
        result.loop_count as u64,
        want["loop_count"].as_u64().unwrap()
    );
    assert_eq!(
        result.manifold_ports as u64,
        want["manifold_ports"].as_u64().unwrap()
    );
    close_default(result.avg_loop_length_m, f(&want["avg_loop_length_m"]));
    assert!(result.loop_length_ok);
}

#[test]
fn gtv_m6_02_heat_pump() {
    let input: HeatPumpInput = serde_json::from_value(inputs("GTV-M6-02")).unwrap();
    let want = expected("GTV-M6-02");
    let result = heat_pump(&input).unwrap();
    close_default(
        result.required_capacity_kw,
        f(&want["required_capacity_kW"]),
    );
    assert_eq!(
        result.recommended_standard_kw as u64,
        want["recommended_standard_kW"].as_u64().unwrap()
    );
    close_default(result.cop_min, f(&want["cop_min"]));
    close_default(result.cop_max, f(&want["cop_max"]));
    assert!(result.bivalent_check_required);
}

#[test]
fn gtv_m6_03_natural_gas() {
    let input = inputs("GTV-M6-03");
    let want = expected("GTV-M6-03");

    let valid_input: NaturalGasInput =
        serde_json::from_value(strip_meta(&input["valid_dn20_case"], &["pipe_nominal"])).unwrap();
    let valid = natural_gas(&valid_input).unwrap();
    close_default(valid.dp_mbar, f(&want["valid_dn20_case"]["dp_mbar"]));
    close_default(
        valid.velocity_m_s,
        f(&want["valid_dn20_case"]["velocity_m_s"]),
    );
    assert_eq!(valid.status, "uygun");

    let small_input: NaturalGasInput = serde_json::from_value(strip_meta(
        &input["undersized_dn15_case"],
        &["pipe_nominal"],
    ))
    .unwrap();
    let small = natural_gas(&small_input).unwrap();
    close_default(small.dp_mbar, f(&want["undersized_dn15_case"]["dp_mbar"]));
    close_default(
        small.velocity_m_s,
        f(&want["undersized_dn15_case"]["velocity_m_s"]),
    );
    assert_eq!(small.status, "basinc_kaybi_asimi");
}
