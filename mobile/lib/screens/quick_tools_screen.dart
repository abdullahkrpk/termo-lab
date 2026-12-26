import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../engine/rust_engine_ffi.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';

/// Stage 3: All 8 quick tools powered exclusively by Rust `isi-kaybi-engine` FFI.
class QuickToolsScreen extends StatefulWidget {
  const QuickToolsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<QuickToolsScreen> createState() => _QuickToolsScreenState();
}

class _QuickToolsScreenState extends State<QuickToolsScreen> {
  final _formKey = GlobalKey<FormState>();
  String _selectedTool = 'radiator';
  Map<String, dynamic>? _result;
  String? _error;

  // Radiator
  final _radHeatCtrl = TextEditingController(text: '1850');
  String _radType = '22PKKP';
  int _radHeight = 600;
  final _radSupplyCtrl = TextEditingController(text: '70');
  final _radReturnCtrl = TextEditingController(text: '55');
  final _radRoomCtrl = TextEditingController(text: '20');

  // Pipe
  final _pipeLoadCtrl = TextEditingController(text: '14');
  final _pipeDtCtrl = TextEditingController(text: '15');
  String _pipeMaterial = 'steel';
  final _pipeMaxVelCtrl = TextEditingController(text: '0.8');

  // Pressure-Pump
  final _ppLoadKwCtrl = TextEditingController(text: '30');
  final _ppDtCtrl = TextEditingController(text: '15');
  final _ppDiaMmCtrl = TextEditingController(text: '25');
  final _ppLenCtrl = TextEditingController(text: '40');
  final _ppZetaCtrl = TextEditingController(text: '5');
  final _ppHeadCtrl = TextEditingController(text: '6');

  // UFH
  final _ufhAreaCtrl = TextEditingController(text: '120');
  final _ufhSpacingCtrl = TextEditingController(text: '15');
  String _ufhPipeSpec = '16x2';
  final _ufhMaxLoopCtrl = TextEditingController(text: '90');

  // Heat Pump
  final _hpLossCtrl = TextEditingController(text: '12');
  int _hpClimateZone = 3;
  final _hpFlowTempCtrl = TextEditingController(text: '45');

  // Natural Gas
  String _ngMode = 'power';
  final _ngPowerCtrl = TextEditingController(text: '24');
  final _ngFlowCtrl = TextEditingController(text: '3.2');
  final _ngLenCtrl = TextEditingController(text: '18');
  final _ngDiaCtrl = TextEditingController(text: '21.6');
  final _ngPressCtrl = TextEditingController(text: '21');

  // Boiler
  final _boilerKcalCtrl = TextEditingController(text: '18500');
  final _boilerSafetyCtrl = TextEditingController(text: '0.10');
  final _boilerDhwCtrl = TextEditingController(text: '4');

  // U-Value
  String _uDir = 'horizontal';
  final _uThickCmCtrl = TextEditingController(text: '19');
  final _uLambdaWCtrl = TextEditingController(text: '0.45');

  static const _tools = [
    ('radiator', 'Radyatör'),
    ('pipe', 'Boru çapı'),
    ('pressure-pump', 'Basınç ve pompa'),
    ('ufh', 'Yerden ısıtma'),
    ('heat-pump', 'Isı pompası'),
    ('natural-gas', 'Doğalgaz'),
    ('boiler', 'Kazan / kombi'),
    ('u-value', 'Yalıtım U'),
  ];

  @override
  void dispose() {
    _radHeatCtrl.dispose();
    _radSupplyCtrl.dispose();
    _radReturnCtrl.dispose();
    _radRoomCtrl.dispose();
    _pipeLoadCtrl.dispose();
    _pipeDtCtrl.dispose();
    _pipeMaxVelCtrl.dispose();
    _ppLoadKwCtrl.dispose();
    _ppDtCtrl.dispose();
    _ppDiaMmCtrl.dispose();
    _ppLenCtrl.dispose();
    _ppZetaCtrl.dispose();
    _ppHeadCtrl.dispose();
    _ufhAreaCtrl.dispose();
    _ufhSpacingCtrl.dispose();
    _ufhMaxLoopCtrl.dispose();
    _hpLossCtrl.dispose();
    _hpFlowTempCtrl.dispose();
    _ngPowerCtrl.dispose();
    _ngFlowCtrl.dispose();
    _ngLenCtrl.dispose();
    _ngDiaCtrl.dispose();
    _ngPressCtrl.dispose();
    _boilerKcalCtrl.dispose();
    _boilerSafetyCtrl.dispose();
    _boilerDhwCtrl.dispose();
    _uThickCmCtrl.dispose();
    _uLambdaWCtrl.dispose();
    super.dispose();
  }

  static final RegExp _strictNumberPattern = RegExp(r'^[+-]?\d+([.,]\d+)?$');

  static double? _parseStrict(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty || !_strictNumberPattern.hasMatch(s)) return null;
    final number = double.tryParse(s.replaceAll(',', '.'));
    return number != null && number.isFinite ? number : null;
  }

  static String? _validatePositive(String? raw, String label) {
    final v = _parseStrict(raw);
    if (v == null) return '$label için geçerli bir sayı gir.';
    if (v <= 0) return '$label 0\'dan büyük olmalı.';
    return null;
  }

  static String? _validateNonNegative(String? raw, String label) {
    final v = _parseStrict(raw);
    if (v == null) return '$label için geçerli bir sayı gir.';
    if (v < 0) return '$label negatif olamaz.';
    return null;
  }

  static String? _validateGasPressure(String? raw) {
    final v = _parseStrict(raw);
    if (v == null) return 'İşletme basıncı için geçerli bir sayı gir.';
    if (v <= 0 || v > 50) {
      return 'İşletme basıncı 0 ile 50 mbar arasında olmalı.';
    }
    return null;
  }

  double _reqNum(TextEditingController c) {
    final v = _parseStrict(c.text);
    if (v == null) {
      throw const RustEngineException(
        code: 'INVALID_NUMBER',
        message: 'Sayısal alanlarda geçersiz değer var.',
      );
    }
    return v;
  }

  void _run() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _result = null;
        _error = null;
      });
      return;
    }
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final engine = widget.controller.engine;
      Map<String, dynamic> out;
      switch (_selectedTool) {
        case 'radiator':
          out = engine.runTool('radiator', {
            'heat_loss_W': _reqNum(_radHeatCtrl),
            'radiator_type': _radType,
            'height_mm': _radHeight,
            'ref_dt_c': 50.0,
            'supply_temp_c': _reqNum(_radSupplyCtrl),
            'return_temp_c': _reqNum(_radReturnCtrl),
            'room_temp_c': _reqNum(_radRoomCtrl),
          });
          break;
        case 'pipe':
          out = engine.runTool('pipe', {
            'load_kW': _reqNum(_pipeLoadCtrl),
            'delta_T_c': _reqNum(_pipeDtCtrl),
            'pipe_material': _pipeMaterial,
            'max_velocity_m_s': _reqNum(_pipeMaxVelCtrl),
          });
          break;
        case 'pressure-pump':
          out = engine.runTool('pressure-pump', {
            'heat_load_W': _reqNum(_ppLoadKwCtrl) * 1000.0,
            'delta_T_c': _reqNum(_ppDtCtrl),
            'inner_diameter_m': _reqNum(_ppDiaMmCtrl) / 1000.0,
            'length_m': _reqNum(_ppLenCtrl),
            'sum_zeta': _reqNum(_ppZetaCtrl),
            'supply_temp_c': 70.0,
            'return_temp_c': 55.0,
            'critical_head_mSS': _reqNum(_ppHeadCtrl),
          });
          break;
        case 'ufh':
          out = engine.runTool('ufh', {
            'area_m2': _reqNum(_ufhAreaCtrl),
            'spacing_cm': _reqNum(_ufhSpacingCtrl),
            'pipe_spec': _ufhPipeSpec,
            'max_loop_length_m': _reqNum(_ufhMaxLoopCtrl),
          });
          break;
        case 'heat-pump':
          out = engine.runTool('heat-pump', {
            'building_loss_kW': _reqNum(_hpLossCtrl),
            'climate_zone': _hpClimateZone,
            'flow_temp_c': _reqNum(_hpFlowTempCtrl),
          });
          break;
        case 'natural-gas':
          final ng = <String, dynamic>{
            'inner_diameter_mm': _reqNum(_ngDiaCtrl),
            'equivalent_length_m': _reqNum(_ngLenCtrl),
            'operating_pressure_mbar': _reqNum(_ngPressCtrl),
          };
          if (_ngMode == 'power') {
            ng['power_kW'] = _reqNum(_ngPowerCtrl);
          } else {
            ng['flow_rate_Nm3_h'] = _reqNum(_ngFlowCtrl);
          }
          out = engine.runTool('natural-gas', ng);
          break;
        case 'boiler':
          out = engine.runTool('boiler', {
            'total_heat_loss_kcal_h': _reqNum(_boilerKcalCtrl),
            'safety_factor': _reqNum(_boilerSafetyCtrl),
            'dhw_load_kW': _reqNum(_boilerDhwCtrl),
          });
          break;
        case 'u-value':
          out = engine.uValue({
            'heat_flow_direction': _uDir,
            'layers': [
              {
                'thickness_m': _reqNum(_uThickCmCtrl) / 100.0,
                'lambda_kcal_mhC':
                    _reqNum(_uLambdaWCtrl) * AppConfig.wToKcalPerHour,
              },
            ],
          });
          break;
        default:
          out = const {};
      }
      setState(() => _result = out);
    } on RustEngineException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      child: ResponsiveContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Hızlı araçlar',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Bir araç seç ve değerleri gir. Hesaplama cihazında yapılır.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _tools.map((item) {
                final selected = _selectedTool == item.$1;
                return ChoiceChip(
                  key: Key('tool_chip_${item.$1}'),
                  label: Text(item.$2),
                  selected: selected,
                  side: BorderSide(
                    color: selected ? t.accentText : t.controlBorder,
                  ),
                  onSelected: (_) => setState(() {
                    _selectedTool = item.$1;
                    _result = null;
                    _error = null;
                  }),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ..._buildToolInputs(),
                      const SizedBox(height: 16),
                      FilledButton(
                        key: const Key('tool_run_btn'),
                        onPressed: _run,
                        child: const Text('Hesapla'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ErrorStateCard(message: _error!, onRetry: _run),
            ],
            if (_result != null) ...[
              const SizedBox(height: 12),
              _ToolResultCard(tool: _selectedTool, result: _result!),
            ],
            const SizedBox(height: 12),
            const DisclaimerBanner(),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildToolInputs() {
    switch (_selectedTool) {
      case 'radiator':
        return [
          TextFormField(
            key: const Key('tool_rad_heat_field'),
            controller: _radHeatCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Isı kaybı (W)'),
            validator: (v) => _validatePositive(v, 'Isı kaybı'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _radType,
            decoration: const InputDecoration(
              labelText: 'Radyatör tipi (EN 442)',
            ),
            items: const [
              '11PK',
              '22PKKP',
              '33PKKPKP',
            ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
            onChanged: (v) {
              if (v != null) setState(() => _radType = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: _radHeight,
            decoration: const InputDecoration(labelText: 'Yükseklik (mm)'),
            items: const [300, 400, 500, 600, 900]
                .map((e) => DropdownMenuItem(value: e, child: Text('$e mm')))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _radHeight = v);
            },
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextFormField(
                  controller: _radSupplyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Gidiş (°C)'),
                  validator: (v) => _validatePositive(v, 'Gidiş'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _radReturnCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Dönüş (°C)'),
                  validator: (v) => _validatePositive(v, 'Dönüş'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _radRoomCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Oda (°C)'),
                  validator: (v) => _validatePositive(v, 'Oda'),
                ),
              ),
            ],
          ),
        ];
      case 'pipe':
        return [
          TextFormField(
            controller: _pipeLoadCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Isı yükü (kW)'),
            validator: (v) => _validatePositive(v, 'Isı yükü'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _pipeDtCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Sıcaklık farkı ΔT (°C)',
            ),
            validator: (v) => _validatePositive(v, 'Sıcaklık farkı'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _pipeMaterial,
            decoration: const InputDecoration(labelText: 'Boru malzemesi'),
            items: const [
              DropdownMenuItem(value: 'steel', child: Text('Çelik')),
              DropdownMenuItem(value: 'ppr', child: Text('PP-R')),
              DropdownMenuItem(value: 'pex', child: Text('PE-X')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _pipeMaterial = v);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _pipeMaxVelCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Azami hız (m/s)'),
            validator: (v) => _validatePositive(v, 'Azami hız'),
          ),
        ];
      case 'pressure-pump':
        return [
          TextFormField(
            controller: _ppLoadKwCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Isı yükü (kW)'),
            validator: (v) => _validatePositive(v, 'Isı yükü'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ppDtCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'ΔT (°C)'),
            validator: (v) => _validatePositive(v, 'ΔT'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ppDiaMmCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Boru iç çapı (mm)'),
            validator: (v) => _validatePositive(v, 'Boru iç çapı'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ppLenCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Hat uzunluğu (m)'),
            validator: (v) => _validatePositive(v, 'Hat uzunluğu'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ppZetaCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Toplam yerel direnç Σζ',
            ),
            validator: (v) => _validateNonNegative(v, 'Yerel direnç'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ppHeadCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Kritik devre yüksekliği (mSS)',
            ),
            validator: (v) => _validatePositive(v, 'Kritik devre yüksekliği'),
          ),
        ];
      case 'ufh':
        return [
          TextFormField(
            controller: _ufhAreaCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Alan (m²)'),
            validator: (v) => _validatePositive(v, 'Alan'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ufhSpacingCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Boru aralığı (cm)'),
            validator: (v) => _validatePositive(v, 'Boru aralığı'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _ufhPipeSpec,
            decoration: const InputDecoration(labelText: 'Boru ölçüsü'),
            items: const [
              '16x2',
              '17x2',
              '20x2',
            ].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
            onChanged: (v) {
              if (v != null) setState(() => _ufhPipeSpec = v);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ufhMaxLoopCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Azami devre boyu (m)',
            ),
            validator: (v) => _validatePositive(v, 'Azami devre boyu'),
          ),
        ];
      case 'heat-pump':
        return [
          TextFormField(
            controller: _hpLossCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Bina ısı kaybı (kW)'),
            validator: (v) => _validatePositive(v, 'Bina ısı kaybı'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: _hpClimateZone,
            decoration: const InputDecoration(labelText: 'İklim bölgesi (1-4)'),
            items: const [1, 2, 3, 4]
                .map(
                  (z) => DropdownMenuItem(value: z, child: Text('$z. bölge')),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _hpClimateZone = v);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _hpFlowTempCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Gidiş suyu sıcaklığı (°C)',
            ),
            validator: (v) => _validatePositive(v, 'Gidiş suyu sıcaklığı'),
          ),
        ];
      case 'natural-gas':
        return [
          DropdownButtonFormField<String>(
            initialValue: _ngMode,
            decoration: const InputDecoration(labelText: 'Girdi türü'),
            items: const [
              DropdownMenuItem(value: 'power', child: Text('Cihaz gücü (kW)')),
              DropdownMenuItem(value: 'flow', child: Text('Debi (Nm³/h)')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _ngMode = v);
            },
          ),
          const SizedBox(height: 10),
          if (_ngMode == 'power')
            TextFormField(
              controller: _ngPowerCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Cihaz gücü (kW)'),
              validator: (v) => _validatePositive(v, 'Cihaz gücü'),
            )
          else
            TextFormField(
              controller: _ngFlowCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Debi (Nm³/h)'),
              validator: (v) => _validatePositive(v, 'Debi'),
            ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ngLenCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Eşdeğer uzunluk (m)'),
            validator: (v) => _validatePositive(v, 'Eşdeğer uzunluk'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ngDiaCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'İç çap (mm)'),
            validator: (v) => _validatePositive(v, 'İç çap'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _ngPressCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'İşletme basıncı (≤50 mbar)',
            ),
            validator: _validateGasPressure,
          ),
        ];
      case 'boiler':
        return [
          TextFormField(
            controller: _boilerKcalCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Toplam ısı kaybı (kcal/h)',
            ),
            validator: (v) => _validatePositive(v, 'Toplam ısı kaybı'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _boilerSafetyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Emniyet katsayısı (örn. 0.10)',
            ),
            validator: (v) => _validateNonNegative(v, 'Emniyet katsayısı'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _boilerDhwCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Kullanım sıcak suyu yükü (kW)',
            ),
            validator: (v) => _validateNonNegative(v, 'Sıcak su yükü'),
          ),
        ];
      case 'u-value':
      default:
        return [
          DropdownButtonFormField<String>(
            initialValue: _uDir,
            decoration: const InputDecoration(labelText: 'Isı akış yönü'),
            items: const [
              DropdownMenuItem(
                value: 'horizontal',
                child: Text('Yatay (duvar)'),
              ),
              DropdownMenuItem(value: 'down', child: Text('Aşağı (döşeme)')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _uDir = v);
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _uThickCmCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Katman kalınlığı (cm)',
            ),
            validator: (v) => _validatePositive(v, 'Katman kalınlığı'),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _uLambdaWCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Isı iletkenlik λ (W/mK)',
            ),
            validator: (v) => _validatePositive(v, 'Isı iletkenlik λ'),
          ),
        ];
    }
  }
}

class _ToolResultCard extends StatelessWidget {
  const _ToolResultCard({required this.tool, required this.result});

  final String tool;
  final Map<String, dynamic> result;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    (String, String)? primary;
    final rows = <(String, String)>[];

    if (tool == 'radiator') {
      primary = (
        'Kurulu güç',
        '${(result['installed_capacity_W'] as num?)?.toStringAsFixed(0) ?? '-'} W',
      );
      rows.addAll([
        (
          'Tip / Yükseklik',
          '${result['radiator_type']} / ${result['height_mm']} mm',
        ),
        ('Parça sayısı', '${result['piece_count']} adet'),
        ('Toplam uzunluk', '${result['total_length_mm']} mm'),
      ]);
    } else if (tool == 'pipe') {
      final flowM3s = (result['flow_rate_m3_s'] as num?)?.toDouble() ?? 0.0;
      final flowLh = flowM3s * 3600.0 * 1000.0;
      primary = ('Seçilen çap', '${result['selected_nominal'] ?? '-'}');
      rows.addAll([
        ('Debi', '${flowLh.toStringAsFixed(1)} L/h'),
        (
          'Hız',
          '${(result['velocity_m_s'] as num?)?.toStringAsFixed(3) ?? '-'} m/s',
        ),
        (
          'Hız uygunluğu',
          result['velocity_ok'] == true ? 'Uygun' : 'Sınır aşımı',
        ),
      ]);
    } else if (tool == 'pressure-pump') {
      final p = result['pressure'] as Map<String, dynamic>? ?? const {};
      final pump = result['pump'] as Map<String, dynamic>? ?? const {};
      primary = (
        'Önerilen basma',
        '${(pump['recommended_pump_head_mSS'] as num?)?.toStringAsFixed(2) ?? '-'} mSS',
      );
      rows.addAll([
        ('Akış rejimi', '${p['flow_regime'] ?? '-'}'),
        (
          'Toplam basınç kaybı',
          '${(p['dp_total_Pa'] as num?)?.toStringAsFixed(0) ?? '-'} Pa',
        ),
        (
          'Pompa debisi',
          '${(pump['pump_flow_m3_h'] as num?)?.toStringAsFixed(2) ?? '-'} m³/h',
        ),
      ]);
    } else if (tool == 'ufh') {
      primary = (
        'Toplam boru',
        '${(result['total_pipe_length_m'] as num?)?.toStringAsFixed(1) ?? '-'} m',
      );
      rows.addAll([
        ('Devre sayısı', '${result['loop_count']}'),
        ('Kollektör ağzı', '${result['manifold_ports']}'),
        (
          'Ortalama devre',
          '${(result['avg_loop_length_m'] as num?)?.toStringAsFixed(1) ?? '-'} m',
        ),
      ]);
    } else if (tool == 'heat-pump') {
      primary = ('Önerilen cihaz', '${result['recommended_standard_kW']} kW');
      rows.addAll([
        (
          'Gerekli kapasite',
          '${(result['required_capacity_kW'] as num?)?.toStringAsFixed(2) ?? '-'} kW',
        ),
        ('COP aralığı', '${result['cop_min']} - ${result['cop_max']}'),
      ]);
    } else if (tool == 'natural-gas') {
      primary = (
        'Basınç düşümü',
        '${(result['dp_mbar'] as num?)?.toStringAsFixed(3) ?? '-'} mbar',
      );
      rows.addAll([
        (
          'Gaz hızı',
          '${(result['velocity_m_s'] as num?)?.toStringAsFixed(2) ?? '-'} m/s',
        ),
        ('Durum', '${result['status']}'),
      ]);
    } else if (tool == 'boiler') {
      primary = (
        'Önerilen standart',
        '${result['recommended_standard_kW']} kW',
      );
      rows.addAll([
        (
          'Gerekli kapasite',
          '${(result['required_capacity_kW'] as num?)?.toStringAsFixed(2) ?? '-'} kW',
        ),
      ]);
    } else if (tool == 'u-value') {
      primary = (
        'U değeri',
        '${(result['U_W_m2K'] as num?)?.toStringAsFixed(4) ?? '-'} W/m²K',
      );
      rows.addAll([
        (
          'K değeri',
          '${(result['K_kcal_m2hC'] as num?)?.toStringAsFixed(4) ?? '-'} kcal/m²h°C',
        ),
        (
          'Toplam direnç R',
          (result['R_total_m2hC_kcal'] as num?)?.toStringAsFixed(4) ?? '-',
        ),
      ]);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hesap sonucu',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (primary != null) ...[
              const SizedBox(height: 8),
              ResultMetric(label: primary.$1, value: primary.$2),
              const SizedBox(height: 12),
            ] else
              const SizedBox(height: 10),
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(r.$1, style: Theme.of(context).textTheme.bodyMedium),
                      Text(
                        r.$2,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: t.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
