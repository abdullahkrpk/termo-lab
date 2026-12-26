import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../engine/rust_engine_ffi.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/pdf_report_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';

/// Stage 3: 3-step Calculation Wizard backed by Rust `isi-kaybi-engine`.
class CalcWizardScreen extends StatefulWidget {
  const CalcWizardScreen({super.key, required this.controller, this.projectId});

  final AppController controller;
  final String? projectId;

  @override
  State<CalcWizardScreen> createState() => _CalcWizardScreenState();
}

class _CalcWizardScreenState extends State<CalcWizardScreen> {
  int _step = 0; // 0: Konum, 1: Mahaller, 2: Sonuç
  bool _loading = true;
  bool _saving = false;
  bool _saveFailed = false;
  bool _calculating = false;
  String? _error;
  String? _lastSavedText;

  bool get _step1Blocked =>
      _selectedSettlement?.isFlagged == true && !_flaggedApproved;

  bool get _step2Locked => _step1Blocked || _nameCtrl.text.trim().isEmpty;

  bool get _step3Locked => _calcResult == null;

  ProjectSummary? _project;
  List<RoomModel> _rooms = const [];
  List<ElementModel> _elements = const [];
  Map<String, dynamic>? _calcResult;

  // Step 1 fields
  final _nameCtrl = TextEditingController(text: 'Yeni Isı Kaybı Projesi');
  final _overrideNoteCtrl = TextEditingController();
  SettlementInfo? _selectedSettlement;
  double _designTempC = -12.0;
  bool _windyRegion = false;
  bool _flaggedApproved = false;
  int _operationMode = 1;
  int _totalFloors = 1;
  String _regime = '75/65/20';

  Timer? _autoSaveTimer;

  @override
  void initState() {
    super.initState();
    widget.controller.ensureReferenceLoaded();
    _initWizard();
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _nameCtrl.dispose();
    _overrideNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _initWizard() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (widget.projectId != null) {
        await _loadProject(widget.projectId!);
      } else {
        final settlements = widget.controller.settlements;
        if (settlements.isNotEmpty) {
          final ankara = settlements.firstWhere(
            (s) => s.name.toUpperCase() == 'ANKARA',
            orElse: () => settlements.first,
          );
          _selectedSettlement = ankara;
          _designTempC = ankara.effectiveTempC;
          _windyRegion = ankara.suggestedWindyRegion ?? ankara.windyRegion;
        }
      }
      if (mounted) setState(() => _loading = false);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadProject(String id) async {
    final detail = await widget.controller.api.getProject(id);
    _project = detail.project;
    _rooms = detail.rooms;
    _elements = detail.elements;
    _nameCtrl.text = detail.project.name;
    _operationMode = detail.project.operationMode;
    _totalFloors = detail.project.totalFloors;
    _regime = detail.project.regime;
    _windyRegion = detail.project.windyRegion;
    if (detail.project.settlementOverrideNote != null) {
      _overrideNoteCtrl.text = detail.project.settlementOverrideNote!;
    }
    final sName = detail.project.settlementName ?? detail.project.district;
    if (sName != null && widget.controller.settlements.isNotEmpty) {
      final matches = widget.controller.settlements.where(
        (s) => s.name.toLowerCase() == sName.toLowerCase(),
      );
      if (matches.isNotEmpty) {
        _selectedSettlement = matches.first;
      }
    }
    _flaggedApproved = _selectedSettlement?.isFlagged != true;
    _designTempC =
        detail.project.designTempC ??
        _selectedSettlement?.effectiveTempC ??
        -12.0;
  }

  Future<void> _refreshRoomsAndElements(String id) async {
    final detail = await widget.controller.api.getProject(id);
    _project = detail.project;
    _rooms = detail.rooms;
    _elements = detail.elements;
  }

  void _scheduleAutoSave() {
    if (_project == null) return;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 700), () {
      _saveStep1();
    });
  }

  Future<bool> _ensureProjectCreated() async {
    if (_step1Blocked) {
      if (mounted) {
        showAppSnackbar(
          context,
          'Önce şüpheli ilçe onayını tamamla.',
          isError: true,
        );
      }
      return false;
    }
    if (_project != null) {
      return await _saveStep1();
    }
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showAppSnackbar(context, 'Proje adını gir.', isError: true);
      return false;
    }
    setState(() => _saving = true);
    try {
      final canSendOverrideNote =
          (_selectedSettlement?.isFlagged != true || _flaggedApproved) &&
          _overrideNoteCtrl.text.trim().isNotEmpty;
      final created = await widget.controller.api.createProject({
        'name': name,
        'province': _selectedSettlement?.name,
        'district': _selectedSettlement?.name,
        'settlement_name': _selectedSettlement?.name,
        'design_temp_c': _designTempC,
        'windy_region': _windyRegion,
        'operation_mode': _operationMode,
        'total_floors': _totalFloors,
        'regime': _regime,
        'unit': 'W',
        if (canSendOverrideNote)
          'settlement_override_note': _overrideNoteCtrl.text.trim(),
      });
      final now = TimeOfDay.now();
      setState(() {
        _project = created;
        _saveFailed = false;
        _lastSavedText =
            'Kaydedildi ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      });
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _saveFailed = true;
          _lastSavedText = 'Kaydedilemedi — tekrar dene';
        });
        showAppSnackbar(context, e.message, isError: true);
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _saveStep1() async {
    if (_project == null) return false;
    setState(() => _saving = true);
    try {
      final canSendOverrideNote =
          (_selectedSettlement?.isFlagged != true || _flaggedApproved) &&
          _overrideNoteCtrl.text.trim().isNotEmpty;
      final updated = await widget.controller.api.patchProject(_project!.id, {
        'name': _nameCtrl.text.trim().isEmpty
            ? _project!.name
            : _nameCtrl.text.trim(),
        'settlement_name': _selectedSettlement?.name,
        'district': _selectedSettlement?.name,
        'design_temp_c': _designTempC,
        'windy_region': _windyRegion,
        'operation_mode': _operationMode,
        'total_floors': _totalFloors,
        'regime': _regime,
        if (canSendOverrideNote)
          'settlement_override_note': _overrideNoteCtrl.text.trim(),
      });
      final now = TimeOfDay.now();
      if (mounted) {
        setState(() {
          _project = updated;
          _saveFailed = false;
          _lastSavedText =
              'Otomatik kaydedildi ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        });
      }
      return true;
    } catch (_) {
      if (mounted) {
        setState(() {
          _saveFailed = true;
          _lastSavedText = 'Kaydedilemedi — tekrar dene';
        });
        showAppSnackbar(
          context,
          'Değişiklikler kaydedilemedi. Bağlantını kontrol edip tekrar dene.',
          isError: true,
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickSettlement() async {
    widget.controller.ensureReferenceLoaded();
    final all = widget.controller.settlements;
    final picked = await showModalBottomSheet<SettlementInfo>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _SettlementPickerSheet(settlements: all),
    );
    if (picked != null) {
      setState(() {
        _selectedSettlement = picked;
        _designTempC = picked.effectiveTempC;
        _windyRegion = picked.suggestedWindyRegion ?? picked.windyRegion;
        _flaggedApproved = !picked.isFlagged;
        _overrideNoteCtrl.clear();
      });
      _scheduleAutoSave();
    }
  }

  Future<void> _addRoomDialog() async {
    final ok = await _ensureProjectCreated();
    if (!ok || !mounted) return;
    final nameCtrl = TextEditingController(text: 'Salon');
    final tempCtrl = TextEditingController(text: '20');
    final floorCtrl = TextEditingController(text: '1');
    String orientation = 'K';
    String? dialogErr;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('Mahal ekle'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dialogErr != null) ...[
                    Text(
                      dialogErr!,
                      style: TextStyle(
                        color: ctx.tokens.dangerText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Mahal adı'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: tempCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'İç sıcaklık (°C)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: floorCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Kat numarası',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: orientation,
                    decoration: const InputDecoration(labelText: 'Yön'),
                    items: const ['K', 'KD', 'D', 'GD', 'G', 'GB', 'B', 'KB']
                        .map((o) => DropdownMenuItem(value: o, child: Text(o)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => orientation = v);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () {
                  final tVal = double.tryParse(
                    tempCtrl.text.trim().replaceAll(',', '.'),
                  );
                  final fVal = int.tryParse(floorCtrl.text.trim());
                  if (nameCtrl.text.trim().isEmpty) {
                    setLocal(() => dialogErr = 'Mahal adını gir.');
                    return;
                  }
                  if (tVal == null || tVal < 5 || tVal > 35) {
                    setLocal(
                      () => dialogErr =
                          'İç sıcaklık 5 ile 35 °C arasında olmalı.',
                    );
                    return;
                  }
                  if (fVal == null || fVal < -5 || fVal > 100) {
                    setLocal(() => dialogErr = 'Geçerli bir kat numarası gir.');
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Ekle'),
              ),
            ],
          ),
        ),
      );

      if (confirmed != true) return;
      try {
        await widget.controller.api.addRoom(_project!.id, {
          'name': nameCtrl.text.trim(),
          'indoor_temp_c': double.parse(
            tempCtrl.text.trim().replaceAll(',', '.'),
          ),
          'floor_no': int.parse(floorCtrl.text.trim()),
          'orientation': orientation,
        });
        await _refreshRoomsAndElements(_project!.id);
        if (mounted) setState(() {});
      } on ApiException catch (e) {
        if (mounted) showAppSnackbar(context, e.message, isError: true);
      }
    } finally {
      nameCtrl.dispose();
      tempCtrl.dispose();
      floorCtrl.dispose();
    }
  }

  Future<void> _addElementDialog(RoomModel room) async {
    String symbol = 'DD';
    String orientation = room.orientation;
    final grossCtrl = TextEditingController(text: '12.0');
    final deductCtrl = TextEditingController(text: '2.0');
    final uCtrl = TextEditingController(text: '0.53');
    final adjacentTempCtrl = TextEditingController(
      text: _designTempC.toStringAsFixed(1),
    );
    String? dialogErr;

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: Text('${room.name} - Yapı elemanı'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dialogErr != null) ...[
                    Text(
                      dialogErr!,
                      style: TextStyle(
                        color: ctx.tokens.dangerText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  DropdownButtonFormField<String>(
                    initialValue: symbol,
                    decoration: const InputDecoration(labelText: 'Sembol'),
                    items: AppConfig.elementSymbols
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => symbol = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: grossCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Brüt alan (m²)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: deductCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Düşülen boşluk (m²)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: uCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'U değeri (W/m²K)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: adjacentTempCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Bitişik / dış sıcaklık (°C)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final calcU = await _openMaterialUValuePicker();
                        if (calcU != null) {
                          uCtrl.text = calcU.toStringAsFixed(4);
                        }
                      },
                      icon: const Icon(Icons.layers_outlined, size: 18),
                      label: const Text('190 malzemeden U hesapla'),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () {
                  final gross = double.tryParse(
                    grossCtrl.text.trim().replaceAll(',', '.'),
                  );
                  final deduct = double.tryParse(
                    deductCtrl.text.trim().replaceAll(',', '.'),
                  );
                  final uVal = double.tryParse(
                    uCtrl.text.trim().replaceAll(',', '.'),
                  );
                  final adjTemp = double.tryParse(
                    adjacentTempCtrl.text.trim().replaceAll(',', '.'),
                  );
                  if (gross == null || gross <= 0) {
                    setLocal(
                      () => dialogErr =
                          'Brüt alan 0\'dan büyük geçerli bir sayı olmalı.',
                    );
                    return;
                  }
                  if (deduct == null || deduct < 0) {
                    setLocal(
                      () => dialogErr = 'Düşülen boşluk 0 veya pozitif olmalı.',
                    );
                    return;
                  }
                  if (gross <= deduct) {
                    setLocal(
                      () => dialogErr =
                          'Brüt alan, düşülen boşluktan büyük olmalı.',
                    );
                    return;
                  }
                  if (uVal == null || uVal <= 0) {
                    setLocal(
                      () => dialogErr =
                          'U değeri 0\'dan büyük geçerli bir sayı olmalı.',
                    );
                    return;
                  }
                  if (adjTemp == null || adjTemp < -60 || adjTemp > 50) {
                    setLocal(
                      () => dialogErr =
                          'Bitişik / dış sıcaklık -60 ile 50 °C arasında olmalı.',
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Ekle'),
              ),
            ],
          ),
        ),
      );

      if (confirmed != true) return;
      try {
        final uVal = double.parse(uCtrl.text.trim().replaceAll(',', '.'));
        final adjTemp = double.parse(
          adjacentTempCtrl.text.trim().replaceAll(',', '.'),
        );
        await widget.controller.api.addElement(_project!.id, room.id, {
          'symbol': symbol,
          'orientation': orientation,
          'gross_area_m2': double.parse(
            grossCtrl.text.trim().replaceAll(',', '.'),
          ),
          'deducted_area_m2': double.parse(
            deductCtrl.text.trim().replaceAll(',', '.'),
          ),
          'u_w_m2k': uVal,
          'k_kcal_m2h_c': uVal * AppConfig.wToKcalPerHour,
          'adjacent_temp_c': adjTemp,
        });
        await _refreshRoomsAndElements(_project!.id);
        if (mounted) setState(() {});
      } on ApiException catch (e) {
        if (mounted) showAppSnackbar(context, e.message, isError: true);
      }
    } finally {
      grossCtrl.dispose();
      deductCtrl.dispose();
      uCtrl.dispose();
      adjacentTempCtrl.dispose();
    }
  }

  Future<double?> _openMaterialUValuePicker() async {
    widget.controller.ensureReferenceLoaded();
    final mats = widget.controller.materials;
    if (mats.isEmpty) return null;
    MaterialInfo selected = mats.first;
    String searchQuery = '';
    final thickCtrl = TextEditingController(text: '20');
    final searchCtrl = TextEditingController();
    String? dialogErr;
    try {
      return await showDialog<double>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) {
            final q = searchQuery.trim().toLowerCase();
            final filtered = q.isEmpty
                ? mats
                : mats
                      .where(
                        (m) =>
                            m.name.toLowerCase().contains(q) ||
                            m.code.toLowerCase().contains(q),
                      )
                      .toList();
            if (filtered.isNotEmpty && !filtered.contains(selected)) {
              selected = filtered.first;
            }
            return AlertDialog(
              title: const Text('Rust motoru ile U değeri'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dialogErr != null) ...[
                    Text(
                      dialogErr!,
                      style: TextStyle(
                        color: ctx.tokens.dangerText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Malzeme ara (190 kayıt)',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) => setLocal(() => searchQuery = v),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<MaterialInfo>(
                    initialValue: filtered.contains(selected) ? selected : null,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Malzeme (${filtered.length} sonuç)',
                    ),
                    items: filtered
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(
                              '${m.name} (λ=${m.lambdaWMK.toStringAsFixed(3)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setLocal(() => selected = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: thickCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Kalınlık (cm)',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Vazgeç'),
                ),
                FilledButton(
                  onPressed: () {
                    final cm = double.tryParse(
                      thickCtrl.text.trim().replaceAll(',', '.'),
                    );
                    if (cm == null || cm <= 0) {
                      setLocal(
                        () => dialogErr =
                            'Kalınlık 0\'dan büyük geçerli bir sayı olmalı.',
                      );
                      return;
                    }
                    try {
                      final out = widget.controller.engine.uValue({
                        'heat_flow_direction': 'horizontal',
                        'layers': [
                          {
                            'thickness_m': cm / 100.0,
                            'lambda_kcal_mhC':
                                selected.lambdaWMK * AppConfig.wToKcalPerHour,
                          },
                        ],
                      });
                      Navigator.pop(ctx, (out['U_W_m2K'] as num?)?.toDouble());
                    } on RustEngineException catch (e) {
                      showAppSnackbar(context, e.message, isError: true);
                    }
                  },
                  child: const Text('Uygula'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      thickCtrl.dispose();
      searchCtrl.dispose();
    }
  }

  Future<void> _runCalculation() async {
    final ok = await _ensureProjectCreated();
    if (!ok) return;
    final isFlagged = _selectedSettlement?.isFlagged == true;
    if (isFlagged && !_flaggedApproved) {
      setState(() => _step = 0);
      if (mounted) {
        showAppSnackbar(
          context,
          '${_selectedSettlement!.name} için şüpheli ilçe onayını tamamlaman gerekir.',
          isError: true,
        );
      }
      return;
    }

    setState(() => _calculating = true);
    try {
      final res = await widget.controller.api.calculateProject(
        _project!.id,
        confirmFlaggedSettlement: _flaggedApproved,
        settlementOverrideNote: _overrideNoteCtrl.text.trim(),
      );
      setState(() {
        _calcResult = res['result'] as Map<String, dynamic>?;
        _step = 2;
      });
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _calculating = false);
    }
  }

  Future<void> _openPdfReport() async {
    if (_project == null || _calcResult == null) return;
    try {
      await PdfReportService.printOrShare(
        project: _project!,
        calcResult: _calcResult!,
      );
    } catch (e) {
      if (mounted) {
        showAppSnackbar(context, 'PDF raporu açılamadı: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: Text(_project?.name ?? 'Yeni Hesap'),
        actions: [
          if (_saving)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_lastSavedText != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Text(
                  _lastSavedText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _saveFailed ? t.dangerText : t.success,
                    fontFeatures: kTabularFigures,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const ResponsiveContainer(child: SkeletonCardList(count: 3))
          : _error != null
          ? ResponsiveContainer(
              child: ErrorStateCard(message: _error!, onRetry: _initWizard),
            )
          : Column(
              children: [
                _StepHeader(
                  current: _step,
                  step2Locked: _step2Locked,
                  step3Locked: _step3Locked,
                  onSelect: (s) {
                    if (s == 1 && _step2Locked) return;
                    if (s == 2 && _step3Locked) return;
                    setState(() => _step = s);
                  },
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: ResponsiveContainer(
                      child: _step == 0
                          ? _buildStep1(context)
                          : _step == 1
                          ? _buildStep2(context)
                          : _buildStep3(context),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildStep1(BuildContext context) {
    final t = context.tokens;
    final s = _selectedSettlement;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '1. Konum ve proje bilgileri',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Proje adı'),
                  onChanged: (_) {
                    setState(() {});
                    _scheduleAutoSave();
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  key: const Key('wizard_settlement_picker'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: _pickSettlement,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'İl / İlçe (548 yerleşim)',
                      suffixIcon: Icon(Icons.search),
                    ),
                    child: Row(
                      children: [
                        if (s?.isFlagged == true) ...[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: t.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            s != null
                                ? '${_titleCaseTr(s.name)} (${_designTempC.toStringAsFixed(0)} °C)'
                                : 'Yerleşim seç',
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontFeatures: kTabularFigures),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (s != null && s.isFlagged) ...[
                  const SizedBox(height: 14),
                  FlaggedDistrictPanel(
                    settlement: s,
                    selectedTempC: _designTempC,
                    windyRegion: _windyRegion,
                    approved: _flaggedApproved,
                    noteController: _overrideNoteCtrl,
                    onTempChanged: (temp) {
                      setState(() {
                        _designTempC = temp;
                        _flaggedApproved = false;
                      });
                      _scheduleAutoSave();
                    },
                    onWindyChanged: (w) {
                      setState(() {
                        _windyRegion = w;
                        _flaggedApproved = false;
                      });
                      _scheduleAutoSave();
                    },
                    onApprove: () {
                      setState(() => _flaggedApproved = true);
                      _scheduleAutoSave();
                    },
                    onResetApproval: () {
                      setState(() => _flaggedApproved = false);
                      _scheduleAutoSave();
                    },
                  ),
                ],
                if (s == null || !s.isFlagged) ...[
                  const SizedBox(height: 12),
                  SwitchListTile(
                    key: const Key('wizard_outer_windy_switch'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Rüzgarlı bölge'),
                    value: _windyRegion,
                    onChanged: (v) {
                      setState(() => _windyRegion = v);
                      _scheduleAutoSave();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _operationMode,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'İşletme modu (TS 2164)',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 1,
                      child: Text(
                        '1 — Sürekli işletme',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 2,
                      child: Text(
                        '2 — Gece kesintili',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 3,
                      child: Text(
                        '3 — Uzun kesintili',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _operationMode = v);
                      _scheduleAutoSave();
                    }
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('wizard_regime_dropdown'),
                  initialValue: AppConfig.radiatorRegimes.contains(_regime)
                      ? _regime
                      : '75/65/20',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Radyatör rejimi',
                  ),
                  items: AppConfig.radiatorRegimes
                      .map(
                        (r) => DropdownMenuItem(value: r, child: Text('$r °C')),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _regime = v);
                      _scheduleAutoSave();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(),
        const SizedBox(height: 14),
        FilledButton(
          key: const Key('wizard_next_step_btn'),
          onPressed: _step1Blocked
              ? null
              : () async {
                  if (_step1Blocked) return;
                  final ok = await _ensureProjectCreated();
                  if (ok && mounted) setState(() => _step = 1);
                },
          child: const Text('Mahallere geç'),
        ),
        if (_step1Blocked) ...[
          const SizedBox(height: 6),
          Text(
            'Önce şüpheli ilçe onayını tamamla.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: t.warnText, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _buildStep2(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '2. Mahaller ve yapı elemanları',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            FilledButton.icon(
              onPressed: _addRoomDialog,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Mahal ekle'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_rooms.isEmpty)
          EmptyStateCard(
            icon: Icons.meeting_room_outlined,
            title: 'Henüz mahal eklenmedi',
            subtitle:
                'Isı kaybı hesabı için en az bir mahal ve yapı elemanı ekle.',
            actionLabel: 'İlk mahali ekle',
            onAction: _addRoomDialog,
          )
        else
          ..._rooms.map((room) {
            final roomEls = _elements
                .where((e) => e.roomId == room.id)
                .toList();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${room.name} (${room.indoorTempC.toStringAsFixed(0)} °C · ${room.orientation})',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontFeatures: kTabularFigures),
                            ),
                          ),
                          IconButton(
                            onPressed: () async {
                              await widget.controller.api.deleteRoom(
                                _project!.id,
                                room.id,
                              );
                              await _refreshRoomsAndElements(_project!.id);
                              if (mounted) setState(() {});
                            },
                            icon: Icon(
                              Icons.delete_outline,
                              color: t.dangerText,
                            ),
                            tooltip: 'Mahali sil',
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (roomEls.isEmpty)
                        Text(
                          'Yapı elemanı eklenmedi.',
                          style: Theme.of(context).textTheme.bodySmall,
                        )
                      else
                        ...roomEls.map((el) {
                          final net = el.grossAreaM2 - el.deductedAreaM2;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${el.symbol} · Net ${net.toStringAsFixed(2)} m²',
                              style: const TextStyle(
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                            subtitle: Text(
                              'U=${(el.uWM2K ?? ((el.kKcalM2hC ?? 0) * AppConfig.kcalPerHourToW)).toStringAsFixed(2)} W/m²K',
                              style: const TextStyle(
                                fontFeatures: kTabularFigures,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                Icons.close,
                                size: 18,
                                color: t.textMuted,
                              ),
                              onPressed: () async {
                                await widget.controller.api.deleteElement(
                                  _project!.id,
                                  room.id,
                                  el.id,
                                );
                                await _refreshRoomsAndElements(_project!.id);
                                if (mounted) setState(() {});
                              },
                            ),
                          );
                        }),
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: () => _addElementDialog(room),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Yapı elemanı ekle'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 12),
        const DisclaimerBanner(),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _calculating ? null : _runCalculation,
          child: _calculating
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: t.onAccent,
                  ),
                )
              : const Text('Rust motoru ile hesapla'),
        ),
      ],
    );
  }

  Widget _buildStep3(BuildContext context) {
    final t = context.tokens;
    final res = _calcResult;
    if (res == null) {
      return EmptyStateCard(
        icon: Icons.calculate_outlined,
        title: 'Henüz hesap yapılmadı',
        subtitle:
            'Mahal ve yapı elemanlarını girdikten sonra hesaplamayı çalıştır.',
        actionLabel: 'Hesapla',
        onAction: _runCalculation,
      );
    }
    final totalW = (res['total_Qh_W'] as num?)?.toDouble() ?? 0.0;
    final totalKw = totalW / 1000.0;
    final boiler = res['boiler'] as Map<String, dynamic>?;
    final rooms = (res['rooms'] as List<dynamic>? ?? const []);

    int totalPieces = 0;
    int totalLengthMm = 0;
    double totalInstalledW = 0.0;
    int totalValves = 0;
    int totalLockshields = 0;
    int totalAirVents = 0;
    int totalBrackets = 0;
    final Set<String> radTypes = {};
    final Set<int> radHeights = {};

    for (final raw in rooms) {
      if (raw is! Map<String, dynamic>) continue;
      final rad = raw['radiator'] as Map<String, dynamic>?;
      if (rad == null) continue;
      final rType = rad['radiator_type']?.toString();
      if (rType != null && rType.isNotEmpty) radTypes.add(rType);
      final h = (rad['height_mm'] as num?)?.toInt();
      if (h != null && h > 0) radHeights.add(h);
      totalPieces += (rad['piece_count'] as num?)?.toInt() ?? 0;
      totalLengthMm += (rad['total_length_mm'] as num?)?.toInt() ?? 0;
      totalInstalledW += (rad['installed_capacity_W'] as num?)?.toDouble() ?? 0.0;
      final bom = rad['bom'] as Map<String, dynamic>?;
      if (bom != null) {
        totalValves += (bom['radiator_valves'] as num?)?.toInt() ?? 0;
        totalLockshields += (bom['lockshield_valves'] as num?)?.toInt() ?? 0;
        totalAirVents += (bom['air_vent_plug_sets'] as num?)?.toInt() ?? 0;
        totalBrackets += (bom['wall_brackets'] as num?)?.toInt() ?? 0;
      }
    }
    final summaryType = radTypes.isEmpty ? '22PKKP' : radTypes.join(', ');
    final summaryHeight = radHeights.isEmpty
        ? '600 mm'
        : '${radHeights.join('/')} mm';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ResultMetric(
                  label: 'Toplam ısı kaybı',
                  value:
                      '${totalW.toStringAsFixed(0)} W (${totalKw.toStringAsFixed(2)} kW)',
                  detail: boiler == null
                      ? null
                      : 'Önerilen kazan / kombi: ${boiler['recommended_standard_kW'] ?? '-'} kW',
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: _openPdfReport,
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('PDF Rapor / Yazdır'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _runCalculation,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Yeniden hesapla'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (totalPieces > 0) ...[
          const SizedBox(height: 12),
          Card(
            key: const Key('wizard_radiator_summary_card'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.view_column_outlined, size: 20, color: t.accentText),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Radyatör Önerisi ve Toplam Metraj (EN 442)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '$summaryType · $summaryHeight · $totalPieces adet · Toplam ${(totalLengthMm / 1000.0).toStringAsFixed(2)} m ($totalLengthMm mm)',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Rejim: $_regime °C${totalInstalledW > 0 ? ' · Kurulu radyatör gücü: ${totalInstalledW.toStringAsFixed(0)} W' : ''}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: t.textSecondary,
                      fontFeatures: kTabularFigures,
                    ),
                  ),
                  if (totalValves > 0 || totalBrackets > 0) ...[
                    const SizedBox(height: 8),
                    Divider(color: t.border, height: 12),
                    Text(
                      'Toplam teferruat: $totalValves vana · $totalLockshields dönüş · $totalAirVents purjör/tapa · $totalBrackets duvar konsolu',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFeatures: kTabularFigures,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        const DisclaimerBanner(),
        const SizedBox(height: 12),
        ...rooms.map((raw) {
          final r = raw as Map<String, dynamic>;
          final rad = r['radiator'] as Map<String, dynamic>? ?? const {};
          final bom = rad['bom'] as Map<String, dynamic>? ?? const {};
          final qh = (r['Qh_W'] ?? r['qh_w'] ?? 0) as num;
          final rType = (rad['radiator_type'] ?? '22PKKP').toString();
          final heightMm = (rad['height_mm'] as num?)?.toInt() ?? 600;
          final pieceCount = (rad['piece_count'] as num?)?.toInt() ?? 1;
          final pieceLenMm = (rad['piece_length_mm'] as num?)?.toInt();
          final totalLenMm = (rad['total_length_mm'] as num?)?.toInt();
          final installedW = (rad['installed_capacity_W'] as num?)?.toDouble();
          final sizeSpec = pieceLenMm != null
              ? '$pieceCount × ($heightMm × $pieceLenMm mm)'
              : '$pieceCount parça · ${totalLenMm ?? '-'} mm';
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            (r['room_name'] ?? 'Mahal').toString(),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          '${qh.toStringAsFixed(0)} W',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: t.accentText,
                                fontFeatures: kTabularFigures,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface2,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: t.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Önerilen radyatör: $rType · $sizeSpec',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: kTabularFigures,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Toplam boy: ${totalLenMm ?? '-'} mm${installedW != null ? ' · Kurulu güç: ${installedW.toStringAsFixed(0)} W' : ''}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: t.textSecondary,
                                  fontFeatures: kTabularFigures,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (bom.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Teferruat: ${bom['radiator_valves'] ?? 0} vana, ${bom['lockshield_valves'] ?? 0} dönüş, ${bom['air_vent_plug_sets'] ?? 0} purjör/tapa, ${bom['wall_brackets'] ?? 0} konsol',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

String _titleCaseTr(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return trimmed;
  String lowerTr(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  String upperFirstTr(String ch) {
    if (ch == 'i') return 'İ';
    if (ch == 'ı') return 'I';
    return ch.toUpperCase();
  }

  return trimmed
      .split(RegExp(r'\s+'))
      .map((word) {
        if (word.isEmpty) return word;
        final low = lowerTr(word);
        return '${upperFirstTr(low[0])}${low.substring(1)}';
      })
      .join(' ');
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.current,
    required this.onSelect,
    this.step2Locked = false,
    this.step3Locked = false,
  });

  final int current;
  final ValueChanged<int> onSelect;
  final bool step2Locked;
  final bool step3Locked;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const labels = ['1. Konum', '2. Mahaller', '3. Sonuç'];
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = current == i;
          final locked = (i == 1 && step2Locked) || (i == 2 && step3Locked);
          return Expanded(
            child: InkWell(
              key: Key('wizard_step_tab_$i'),
              borderRadius: BorderRadius.circular(8),
              onTap: locked ? null : () => onSelect(i),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? t.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (locked) ...[
                      Icon(Icons.lock_outline, size: 16, color: t.textMuted),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        labels[i],
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: locked
                              ? t.textMuted
                              : (active ? t.accentText : t.textSecondary),
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _SettlementPickerSheet extends StatefulWidget {
  const _SettlementPickerSheet({required this.settlements});

  final List<SettlementInfo> settlements;

  @override
  State<_SettlementPickerSheet> createState() => _SettlementPickerSheetState();
}

class _SettlementPickerSheetState extends State<_SettlementPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final filtered = widget.settlements
        .where(
          (s) => s.name.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.94,
        builder: (ctx, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'İl veya ilçe ara (548 yerleşim)',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: filtered.length,
                itemBuilder: (ctx, idx) {
                  final s = filtered[idx];
                  final displayName = _titleCaseTr(s.name);
                  final rawTempStr = s.designTempC != null
                      ? '${s.designTempC!.toStringAsFixed(1).replaceAll('.', ',')} °C (ham)'
                      : '${s.rawText ?? '-'} (ham)';
                  final suggestedStr =
                      'Önerilen: ${(s.suggestedTempC ?? s.effectiveTempC).toStringAsFixed(1).replaceAll('.', ',')} °C';
                  return ListTile(
                    minVerticalPadding: 10,
                    onTap: () => Navigator.pop(ctx, s),
                    leading: s.isFlagged
                        ? Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: t.accent,
                              shape: BoxShape.circle,
                            ),
                          )
                        : Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: t.textMuted,
                          ),
                    title: Text(displayName),
                    subtitle: s.isFlagged
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                rawTempStr,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: t.textMuted,
                                      decoration: TextDecoration.lineThrough,
                                      fontFeatures: kTabularFigures,
                                    ),
                              ),
                              Text(
                                suggestedStr,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: t.warnText,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: kTabularFigures,
                                    ),
                              ),
                            ],
                          )
                        : Text(
                            '${s.effectiveTempC.toStringAsFixed(0)} °C',
                            style: TextStyle(
                              color: t.textSecondary,
                              fontFeatures: kTabularFigures,
                            ),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
