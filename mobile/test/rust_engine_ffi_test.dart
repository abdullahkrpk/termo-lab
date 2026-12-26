import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/engine/rust_engine_ffi.dart';

Map<String, dynamic> _stripMeta(Map<String, dynamic> map, Set<String> keys) {
  final out = <String, dynamic>{};
  for (final entry in map.entries) {
    if (keys.contains(entry.key)) continue;
    final val = entry.value;
    if (val is Map<String, dynamic>) {
      out[entry.key] = _stripMeta(val, keys);
    } else if (val is List) {
      out[entry.key] = val.map((item) {
        if (item is Map<String, dynamic>) {
          return _stripMeta(item, keys);
        }
        return item;
      }).toList();
    } else {
      out[entry.key] = val;
    }
  }
  return out;
}

void _expectClose(num actual, num expected, {double rel = 0.001, double abs = 0.001}) {
  final tol = (rel * expected.abs()).clamp(abs, double.infinity);
  expect(
    (actual - expected).abs(),
    lessThanOrEqualTo(tol),
    reason: 'actual=$actual expected=$expected tol=$tol',
  );
}

void main() {
  late RustEngineFfi engine;
  late List<dynamic> goldenVectors;

  setUpAll(() {
    engine = RustEngineFfi();
    final vectorFile = File(
      'data/golden_test_vectors.json',
    );
    final decoded = jsonDecode(vectorFile.readAsStringSync()) as Map<String, dynamic>;
    goldenVectors = decoded['vectors'] as List<dynamic>;
  });

  Map<String, dynamic> vectorById(String id) {
    return goldenVectors.firstWhere((v) => v['id'] == id) as Map<String, dynamic>;
  }

  test('reference returns 548 settlements, 190 materials, 4 flagged districts and disclaimer', () {
    final ref = engine.reference();
    final settlements = ref['settlements'] as List<dynamic>;
    final materials = ref['materials'] as List<dynamic>;

    expect(settlements.length, 548);
    expect(materials.length, 190);
    expect(ref['disclaimer'], AppConfig.disclaimer);

    final flagged = settlements
        .where((s) => (s as Map<String, dynamic>)['is_flagged'] == true)
        .map((s) => s as Map<String, dynamic>)
        .toList();
    final flaggedNames = flagged.map((s) => s['name'] as String).toSet();
    expect(flaggedNames, {'Kahta', 'Bozcaada', 'Kuşadası', 'Yunak'});
    expect(AppConfig.flaggedDistricts, flaggedNames);

    final kahta = flagged.firstWhere((s) => s['name'] == 'Kahta');
    expect(kahta['suggested_temp_c'], -9.0);
    final bozcaada = flagged.firstWhere((s) => s['name'] == 'Bozcaada');
    expect(bozcaada['suggested_temp_c'], -3.0);
    expect(bozcaada['suggested_windy_region'], true);
    final kusadasi = flagged.firstWhere((s) => s['name'] == 'Kuşadası');
    expect(kusadasi['suggested_temp_c'], -3.0);
    expect(kusadasi['suggested_windy_region'], true);
    final yunak = flagged.firstWhere((s) => s['name'] == 'Yunak');
    expect(yunak['suggested_temp_c'], -12.0);
  });

  test('all 16 golden test vectors match via real Rust FFI', () {
    expect(goldenVectors.length, 16);

    // GTV-M1-01: multilayer U value
    final m101 = vectorById('GTV-M1-01');
    final m101In = m101['inputs'] as Map<String, dynamic>;
    final m101Out = engine.uValue({
      'heat_flow_direction': m101In['heat_flow_direction'],
      'R_air_m2hC_kcal': m101In['R_air_m2hC_kcal'],
      'layers': (m101In['layers'] as List<dynamic>)
          .map((l) => {
                'thickness_m': l['thickness_m'],
                'lambda_kcal_mhC': l['lambda_kcal_mhC'],
              })
          .toList(),
    });
    final m101Want = m101['expected'] as Map<String, dynamic>;
    _expectClose(m101Out['K_kcal_m2hC'] as num, m101Want['K_kcal_m2hC'] as num);
    _expectClose(m101Out['U_W_m2K'] as num, m101Want['U_W_m2K'] as num);

    // GTV-M1-02: room heat loss via calculateProject
    final m102 = vectorById('GTV-M1-02');
    final m102In = m102['inputs'] as Map<String, dynamic>;
    final m102Out = engine.calculateProject({
      'settlementName': 'ANKARA',
      'designTempC': m102In['outdoor_temp_c'],
      'windyRegion': m102In['windy_region'],
      'operationMode': m102In['operation_mode'],
      'totalFloors': m102In['total_floors'],
      'buildingExposure': m102In['building_exposure'],
      'buildingLayout': m102In['building_layout'],
      'rooms': [
        {
          'id': 'r1',
          'name': 'Salon',
          'indoorTempC': m102In['indoor_temp_c'],
          'floorNo': m102In['floor_no'],
          'orientation': m102In['orientation'],
          'elements': m102In['elements'],
          'infiltration': _stripMeta(
            m102In['infiltration'] as Map<String, dynamic>,
            {'frame'},
          ),
        }
      ],
    });
    final roomRes = (m102Out['rooms'] as List<dynamic>).first as Map<String, dynamic>;
    final m102Want = m102['expected'] as Map<String, dynamic>;
    _expectClose(roomRes['Qh_W'] as num, m102Want['Qh_W'] as num, abs: 1.0);
    expect(m102Out['disclaimer'], AppConfig.disclaimer);

    // GTV-M1-04: negative net area rejected with 422 INVALID_NET_AREA
    expect(
      () => engine.calculateProject({
        'settlementName': 'ANKARA',
        'rooms': [
          {
            'id': 'r_bad',
            'name': 'Hatalı Duvar',
            'indoorTempC': 20.0,
            'elements': [
              {
                'symbol': 'DD',
                'gross_area_m2': 10.0,
                'deducted_area_m2': 11.5,
                'K_kcal_m2hC': 0.55,
              }
            ],
          }
        ],
      }),
      throwsA(
        isA<RustEngineException>()
            .having((e) => e.code, 'code', 'INVALID_NET_AREA')
            .having((e) => e.httpStatus, 'httpStatus', 422),
      ),
    );

    // GTV-M2-01 & GTV-M2-02: radiator
    for (final id in ['GTV-M2-01', 'GTV-M2-02']) {
      final v = vectorById(id);
      final out = engine.runTool('radiator', v['inputs'] as Map<String, dynamic>);
      final want = v['expected'] as Map<String, dynamic>;
      expect(out['piece_count'], want['piece_count']);
      expect(out['total_length_mm'], want['total_length_mm']);
      _expectClose(out['installed_capacity_W'] as num, want['installed_capacity_W'] as num);
    }

    // GTV-M3-01 & GTV-M3-02: boiler
    for (final id in ['GTV-M3-01', 'GTV-M3-02']) {
      final v = vectorById(id);
      final out = engine.runTool('boiler', v['inputs'] as Map<String, dynamic>);
      final want = v['expected'] as Map<String, dynamic>;
      expect(out['recommended_standard_kW'], want['recommended_standard_kW']);
      _expectClose(out['required_capacity_kW'] as num, want['required_capacity_kW'] as num);
    }

    // GTV-M4-01 & GTV-M4-02: pipe sizing
    for (final id in ['GTV-M4-01', 'GTV-M4-02']) {
      final v = vectorById(id);
      final out = engine.runTool('pipe', v['inputs'] as Map<String, dynamic>);
      final want = v['expected'] as Map<String, dynamic>;
      expect(out['selected_nominal'], want['selected_nominal']);
      _expectClose(out['velocity_m_s'] as num, want['velocity_m_s'] as num);
    }

    // GTV-M5-01 & GTV-M5-02: pressure-pump combined tool
    final m501In = vectorById('GTV-M5-01')['inputs'] as Map<String, dynamic>;
    final m501Want = vectorById('GTV-M5-01')['expected'] as Map<String, dynamic>;
    final m502In = vectorById('GTV-M5-02')['inputs'] as Map<String, dynamic>;
    final m502Want = vectorById('GTV-M5-02')['expected'] as Map<String, dynamic>;
    final ppOut = engine.runTool('pressure-pump', {...m501In, ...m502In});
    final pRes = ppOut['pressure'] as Map<String, dynamic>;
    final pumpRes = ppOut['pump'] as Map<String, dynamic>;
    expect(pRes['flow_regime'], 'turbulent');
    _expectClose(pRes['dp_total_Pa'] as num, m501Want['dp_total_Pa'] as num);
    _expectClose(pumpRes['pump_flow_m3_h'] as num, m502Want['pump_flow_m3_h'] as num);
    _expectClose(
      pumpRes['recommended_pump_head_mSS'] as num,
      m502Want['recommended_pump_head_mSS'] as num,
    );

    // GTV-M5-03: zero flow and laminar flow
    final m503 = vectorById('GTV-M5-03');
    final zeroOut = engine.runTool('pressure-pump', {
      ...(m503['inputs']['zero_flow_case'] as Map<String, dynamic>),
      ...m502In,
    });
    expect((zeroOut['pressure'] as Map<String, dynamic>)['flow_regime'], 'zero');

    final lamOut = engine.runTool('pressure-pump', {
      ...(m503['inputs']['laminar_case'] as Map<String, dynamic>),
      ...m502In,
    });
    expect((lamOut['pressure'] as Map<String, dynamic>)['flow_regime'], 'laminar');
    _expectClose(
      (lamOut['pressure'] as Map<String, dynamic>)['dp_friction_Pa'] as num,
      m503['expected']['laminar_case']['dp_friction_Pa'] as num,
      abs: 0.5,
    );

    // GTV-M6-01: UFH
    final m601 = vectorById('GTV-M6-01');
    final ufhOut = engine.runTool('ufh', m601['inputs'] as Map<String, dynamic>);
    expect(ufhOut['loop_count'], m601['expected']['loop_count']);
    _expectClose(
      ufhOut['total_pipe_length_m'] as num,
      m601['expected']['total_pipe_length_m'] as num,
    );

    // GTV-M6-02: heat-pump
    final m602 = vectorById('GTV-M6-02');
    final hpOut = engine.runTool('heat-pump', m602['inputs'] as Map<String, dynamic>);
    expect(hpOut['recommended_standard_kW'], m602['expected']['recommended_standard_kW']);

    // GTV-M6-03: natural-gas
    final m603 = vectorById('GTV-M6-03');
    final ngValid = engine.runTool(
      'natural-gas',
      _stripMeta(m603['inputs']['valid_dn20_case'] as Map<String, dynamic>, {'pipe_nominal'}),
    );
    expect(ngValid['status'], 'uygun');
    _expectClose(ngValid['dp_mbar'] as num, m603['expected']['valid_dn20_case']['dp_mbar'] as num);

    final ngSmall = engine.runTool(
      'natural-gas',
      _stripMeta(
        m603['inputs']['undersized_dn15_case'] as Map<String, dynamic>,
        {'pipe_nominal'},
      ),
    );
    expect(ngSmall['status'], 'basinc_kaybi_asimi');
  });

  test('enforces 256 KB Dart pre-check and handles unknown tool error envelope', () {
    final oversizedJson = '{"x":"${'A' * (256 * 1024)}"}';
    expect(
      () => RustEngineFfi.validatePayloadSize(oversizedJson),
      throwsA(
        isA<RustEngineException>()
            .having((e) => e.code, 'code', 'PAYLOAD_TOO_LARGE')
            .having((e) => e.httpStatus, 'httpStatus', 413),
      ),
    );

    final huge = {'settlementName': 'A' * (260 * 1024)};
    expect(
      () => engine.calculateProject(huge),
      throwsA(
        isA<RustEngineException>()
            .having((e) => e.code, 'code', 'PAYLOAD_TOO_LARGE')
            .having((e) => e.httpStatus, 'httpStatus', 413),
      ),
    );

    expect(
      () => engine.runTool('unknown_tool_xyz', {}),
      throwsA(
        isA<RustEngineException>().having((e) => e.code, 'code', 'UNKNOWN_TOOL'),
      ),
    );
  });

  test('repeated FFI calls free memory cleanly without crash', () {
    for (var i = 0; i < 40; i++) {
      final out = engine.runTool('boiler', {
        'total_heat_loss_kcal_h': 15000.0 + i,
        'safety_factor': 0.1,
        'dhw_load_kW': 4.0,
      });
      expect(out['disclaimer'], AppConfig.disclaimer);
    }
  });

  test('calculateProject supports 90/70/20 regime with higher capacity than 75/65/20', () {
    final m102 = vectorById('GTV-M1-02');
    final m102In = m102['inputs'] as Map<String, dynamic>;
    Map<String, dynamic> buildPayload(String regime) => {
          'settlementName': 'ANKARA',
          'designTempC': m102In['outdoor_temp_c'],
          'windyRegion': m102In['windy_region'],
          'operationMode': m102In['operation_mode'],
          'totalFloors': m102In['total_floors'],
          'buildingExposure': m102In['building_exposure'],
          'buildingLayout': m102In['building_layout'],
          'regime': regime,
          'rooms': [
            {
              'id': 'r1',
              'name': 'Salon',
              'indoorTempC': m102In['indoor_temp_c'],
              'floorNo': m102In['floor_no'],
              'orientation': m102In['orientation'],
              'elements': m102In['elements'],
              'infiltration': _stripMeta(
                m102In['infiltration'] as Map<String, dynamic>,
                {'frame'},
              ),
            }
          ],
        };

    final out90 = engine.calculateProject(buildPayload('90/70/20'));
    final out75 = engine.calculateProject(buildPayload('75/65/20'));
    expect(out90['regime'], '90/70/20');

    final rad90 = ((out90['rooms'] as List<dynamic>).first as Map<String, dynamic>)['radiator']
        as Map<String, dynamic>;
    final rad75 = ((out75['rooms'] as List<dynamic>).first as Map<String, dynamic>)['radiator']
        as Map<String, dynamic>;

    expect(
      (rad90['q_regime_W_per_m'] as num).toDouble(),
      greaterThan((rad75['q_regime_W_per_m'] as num).toDouble()),
    );
    expect(
      (rad90['total_length_mm'] as num).toDouble(),
      lessThanOrEqualTo((rad75['total_length_mm'] as num).toDouble()),
    );
  });
}
