//! 5 zorunlu kritik kenar durumu ve API/JSON sözleşmesi testleri.

use isi_kaybi_engine::data;
use isi_kaybi_engine::heat_loss::{net_area, RoomHeatLossInput};
use isi_kaybi_engine::pressure_pump::{darcy_weisbach, DarcyInput};
use isi_kaybi_engine::radiator::{size_radiator, RadiatorInput};
use isi_kaybi_engine::{calculate_project, run_tool, u_value};
use serde_json::json;

#[test]
fn critical_1_negative_or_zero_net_area_is_rejected() {
    let error = net_area(10.0, 11.5).expect_err("net alan hatası beklenir");
    assert_eq!(error.error_code, "INVALID_NET_AREA");
    assert_eq!(error.http_status, 422);
    assert!(net_area(10.0, 10.0).is_err(), "brüt = boşluk reddedilmeli");
    assert!(net_area(-1.0, 0.0).is_err(), "negatif brüt reddedilmeli");
    assert_eq!(net_area(10.0, 4.0).unwrap(), 6.0);
}

#[test]
fn critical_2_table_3_6_clamping_reports_warning() {
    let (value, clamped) =
        isi_kaybi_engine::heat_loss::unheated_space_temp("attic_K_lt_2", -30.0).unwrap();
    assert!(clamped, "aralık dışı sıcaklık kenetlenmeli");
    assert!(value <= -16.0);
}

#[test]
fn critical_3_flagged_districts_never_use_raw_value_silently() {
    for name in ["Kahta", "Bozcaada", "Kuşadası", "Yunak"] {
        let settlement = data::settlement(name).unwrap_or_else(|| panic!("{name} bulunamadı"));
        assert!(settlement.is_flagged, "{name} bayraklı olmalı");
        assert!(
            settlement.suggested_temp_c.is_some(),
            "{name} için önerilen değer zorunlu"
        );
    }

    // Ankara gibi normal bir il bayraklı değildir.
    assert!(!data::settlement("ANKARA").unwrap().is_flagged);

    // Şüpheli ilçe projede: ham değer yerine öneri + uyarı döner.
    let payload = json!({
        "name": "Kahta test",
        "settlementName": "Kahta",
        "rooms": []
    });
    let result = calculate_project(&payload).unwrap();
    let warnings = result["warnings"].as_array().unwrap();
    assert_eq!(warnings[0]["code"], "FLAGGED_SETTLEMENT");
    let suggested = warnings[0]["suggested_temp_c"].as_f64().unwrap();
    assert_eq!(suggested, -9.0);

    // Açık mühendis onayı ham değeri kullanabilir ama uyarı kalır.
    let override_payload = json!({
        "name": "Kahta test",
        "settlementName": "Kahta",
        "designTempC": -6.0,
        "rooms": []
    });
    let overridden = calculate_project(&override_payload).unwrap();
    assert_eq!(
        overridden["warnings"][0]["code"],
        "FLAGGED_SETTLEMENT_OVERRIDE"
    );
}

#[test]
fn critical_4_bom_multiplies_for_radiators_over_2000mm() {
    let result = size_radiator(&RadiatorInput {
        heat_loss_w: 4600.0,
        radiator_type: "22PKKP".into(),
        height_mm: 600,
        q_ref_w_per_m: Some(1740.0),
        supply_temp_c: 75.0,
        return_temp_c: 65.0,
        room_temp_c: 20.0,
        ..RadiatorInput::default()
    })
    .unwrap();
    assert_eq!(result.piece_count, 2);
    assert_eq!(result.piece_length_mm, 1400);
    assert_eq!(result.bom.radiator_valves, 2);
    assert_eq!(result.bom.wall_brackets, 4);
}

#[test]
fn critical_5_zero_flow_and_zero_viscosity_guards() {
    let zero = darcy_weisbach(&DarcyInput {
        inner_diameter_m: 0.016,
        length_m: 10.0,
        flow_rate_l_s: Some(0.0),
        velocity_m_s: None,
        rho_kg_m3: 980.0,
        kinematic_viscosity_m2_s: 5.55e-7,
        roughness_m: 0.0001,
        sum_zeta: 2.5,
        pipe_nominal: None,
    })
    .unwrap();
    assert_eq!(zero.flow_regime, "zero");
    assert_eq!(zero.dp_total_pa, 0.0);

    let bad_viscosity = darcy_weisbach(&DarcyInput {
        inner_diameter_m: 0.016,
        length_m: 10.0,
        flow_rate_l_s: Some(0.2),
        velocity_m_s: None,
        rho_kg_m3: 980.0,
        kinematic_viscosity_m2_s: 0.0,
        roughness_m: 0.0001,
        sum_zeta: 0.0,
        pipe_nominal: None,
    });
    assert!(
        bad_viscosity.is_err(),
        "sıfır viskozite bölme hatası vermemeli"
    );

    let bad_density = darcy_weisbach(&DarcyInput {
        inner_diameter_m: 0.016,
        length_m: 10.0,
        velocity_m_s: Some(0.5),
        flow_rate_l_s: None,
        rho_kg_m3: 0.0,
        kinematic_viscosity_m2_s: 5.55e-7,
        roughness_m: 0.0001,
        sum_zeta: 0.0,
        pipe_nominal: None,
    });
    assert!(
        bad_density.is_err(),
        "sıfır yoğunluk bölme hatası vermemeli"
    );
}

#[test]
fn room_heat_loss_rejects_indoor_below_outdoor() {
    let input: RoomHeatLossInput = serde_json::from_value(json!({
        "indoor_temp_c": 10.0,
        "outdoor_temp_c": 20.0,
        "elements": []
    }))
    .unwrap();
    assert!(isi_kaybi_engine::heat_loss::room_heat_loss(&input).is_err());
}

#[test]
fn data_has_548_settlements_and_190_materials() {
    assert_eq!(data::settlements().len(), 548);
    assert_eq!(data::materials().len(), 190);
    assert!(data::table("table_3_14_H_factor").is_ok());
}

#[test]
fn run_tool_radiator_and_disclaimer() {
    let result = run_tool(
        "radiator",
        &json!({
            "heat_loss_W": 1850.0,
            "radiator_type": "22PKKP",
            "height_mm": 600,
            "supply_temp_c": 70.0,
            "return_temp_c": 55.0,
            "room_temp_c": 20.0
        }),
    )
    .unwrap();
    assert_eq!(result["piece_length_mm"], 1400);
    assert!(result["installed_capacity_W"].as_f64().unwrap() > 1900.0);
    assert!(result["disclaimer"]
        .as_str()
        .unwrap()
        .starts_with("Ön hesaplama sonucudur"));
}

#[test]
fn run_tool_unknown_id_is_explicit() {
    let error = run_tool("bilinmeyen", &json!({})).expect_err("bilinmeyen araç hata vermeli");
    assert_eq!(error.error_code, "UNKNOWN_TOOL");
}

#[test]
fn u_value_uses_table_3_3_surface_resistances() {
    let result = u_value(&json!({
        "heat_flow_direction": "horizontal",
        "layers": [
            { "thickness_m": 0.02, "lambda_kcal_mhC": 0.75 },
            { "thickness_m": 0.19, "lambda_kcal_mhC": 0.39 },
            { "thickness_m": 0.05, "lambda_kcal_mhC": 0.034 },
            { "thickness_m": 0.02, "lambda_kcal_mhC": 1.2 }
        ]
    }))
    .unwrap();
    let u = result["U_W_m2K"].as_f64().unwrap();
    assert!(
        (u - 0.5308).abs() < 0.001,
        "U değeri 0,5308 beklenir, bulunan {u}"
    );
}

#[test]
fn project_chain_produces_radiator_and_boiler() {
    let payload = json!({
        "name": "Ankara Villa",
        "settlementName": "ANKARA",
        "designTempC": -12.0,
        "windyRegion": true,
        "regime": "75/65/20",
        "rooms": [{
            "id": "rm_01",
            "name": "Salon",
            "indoorTempC": 22.0,
            "orientation": "KB",
            "elements": [{
                "symbol": "DD",
                "orientation": "KB",
                "gross_area_m2": 18.2,
                "deducted_area_m2": 4.2,
                "K_kcal_m2hC": 0.4564,
                "adjacent_temp_c": -12.0
            }]
        }]
    });
    let result = calculate_project(&payload).unwrap();
    let room = &result["rooms"][0];
    assert!(room["radiator"]["piece_count"].as_u64().unwrap() >= 1);
    assert!(
        result["boiler"]["recommended_standard_kW"]
            .as_u64()
            .unwrap()
            >= 12
    );
    assert_eq!(room["room_id"], "rm_01");
    assert!(result["disclaimer"].as_str().is_some());
}

#[test]
fn coastal_flagged_districts_suggest_windy_region() {
    for name in ["Bozcaada", "Kuşadası"] {
        let settlement = data::settlement(name).unwrap_or_else(|| panic!("{name} bulunamadı"));
        assert_eq!(
            settlement.suggested_windy_region,
            Some(true),
            "{name} için önerilen rüzgarlı bölge true olmalı"
        );
    }
}

#[test]
fn non_finite_inputs_are_rejected_with_stable_code() {
    let nan_layer = isi_kaybi_engine::heat_loss::overall_k(
        &[isi_kaybi_engine::heat_loss::Layer {
            thickness_m: f64::INFINITY,
            lambda_kcal_mh_c: 0.5,
        }],
        0.12,
        0.04,
        0.0,
    );
    assert_eq!(nan_layer.unwrap_err().error_code, "NON_FINITE_INPUT");

    let nan_radiator = size_radiator(&RadiatorInput {
        heat_loss_w: f64::NAN,
        ..RadiatorInput::default()
    });
    assert_eq!(nan_radiator.unwrap_err().error_code, "NON_FINITE_INPUT");

    let bad_velocity = darcy_weisbach(&DarcyInput {
        inner_diameter_m: 0.02,
        length_m: 10.0,
        flow_rate_l_s: None,
        velocity_m_s: Some(f64::INFINITY),
        rho_kg_m3: 980.0,
        kinematic_viscosity_m2_s: 5.55e-7,
        roughness_m: 0.0001,
        sum_zeta: 0.0,
        pipe_nominal: None,
    });
    assert_eq!(bad_velocity.unwrap_err().error_code, "NON_FINITE_INPUT");

    let bad_gas = run_tool(
        "natural-gas",
        &json!({
            "inner_diameter_mm": 26.0,
            "equivalent_length_m": 25.0,
            "power_kW": 12.0,
            "specific_gravity_s": "NaN"
        }),
    );
    assert!(bad_gas.is_err(), "geçersiz sayı alanı reddedilmeli");

    let bad_power = isi_kaybi_engine::extra_tools::natural_gas(
        &isi_kaybi_engine::extra_tools::NaturalGasInput {
            inner_diameter_mm: 26.0,
            equivalent_length_m: 25.0,
            flow_rate_nm3_h: None,
            power_kw: Some(f64::NAN),
            specific_gravity_s: 0.62,
            max_dp_mbar: 1.8,
            max_velocity_m_s: 6.0,
            operating_pressure_mbar: 21.0,
        },
    );
    assert_eq!(bad_power.unwrap_err().error_code, "NON_FINITE_INPUT");
}

#[test]
fn unknown_json_fields_are_rejected() {
    let error = run_tool(
        "radiator",
        &json!({"heat_loss_W": 1850.0, "bilinmeyen_alan": 1.0}),
    )
    .expect_err("bilinmeyen alan reddedilmeli");
    assert!(
        error.message.contains("bilinmeyen_alan"),
        "hata mesajı alanı adlandırmalı: {}",
        error.message
    );

    let layer_error = u_value(&json!({
        "layers": [{"thickness_m": 0.02, "lambda_kcal_mhC": 0.75, "renk": "beyaz"}]
    }))
    .expect_err("katmanda bilinmeyen alan reddedilmeli");
    assert!(layer_error.message.contains("renk"));
}

#[test]
fn natural_gas_accepts_power_instead_of_flow() {
    let from_power = run_tool(
        "natural-gas",
        &json!({
            "inner_diameter_mm": 26.0,
            "equivalent_length_m": 25.0,
            "power_kW": 12.0
        }),
    )
    .unwrap();
    let from_flow = run_tool(
        "natural-gas",
        &json!({
            "inner_diameter_mm": 26.0,
            "equivalent_length_m": 25.0,
            "flow_rate_Nm3_h": 12.0 / 9.593
        }),
    )
    .unwrap();
    let power_dp = from_power["dp_mbar"].as_f64().unwrap();
    let flow_dp = from_flow["dp_mbar"].as_f64().unwrap();
    assert!((power_dp - flow_dp).abs() < 1e-9, "debi güçten türetilmeli");

    let neither = run_tool(
        "natural-gas",
        &json!({"inner_diameter_mm": 26.0, "equivalent_length_m": 25.0}),
    );
    assert!(neither.is_err(), "debi ve güç yoksa hata dönmeli");
}

#[test]
fn pressure_pump_derives_flow_from_pump_selection() {
    let result = run_tool(
        "pressure-pump",
        &json!({
            "inner_diameter_m": 0.02,
            "length_m": 30.0,
            "sum_zeta": 5.0,
            "heat_load_W": 12000.0,
            "critical_head_mSS": 3.0
        }),
    )
    .unwrap();
    let velocity = result["pressure"]["velocity_m_s"].as_f64().unwrap();
    assert!(velocity > 0.0, "pompa debisinden hız türetilmeli");
    let pump_flow = result["pump"]["pump_flow_m3_h"].as_f64().unwrap();
    assert!(pump_flow > 0.0);
}
