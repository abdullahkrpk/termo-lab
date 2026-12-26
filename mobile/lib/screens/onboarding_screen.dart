import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../services/api_client.dart';
import '../state/app_controller.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';

/// Stage 2: Mandatory 3-field Onboarding (`full_name`, `usage_type`, `profession_group`).
/// Company name and MMO registration number are strictly forbidden.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _nameCtrl = TextEditingController();
  String? _usageType;
  String? _professionGroup;
  bool _busy = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final u = widget.controller.user;
    if (u?.fullName != null) _nameCtrl.text = u!.fullName!;
    _usageType = u?.usageType;
    _professionGroup = u?.professionGroup;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2 || name.length > 80) {
      setState(() => _errorText = 'İsim soyisim 2 ile 80 karakter arasında olmalı.');
      return;
    }
    if (_usageType == null) {
      setState(() => _errorText = 'Kullanım tipini seç (Ticari veya Bireysel).');
      return;
    }
    if (_professionGroup == null) {
      setState(() => _errorText = 'Meslek grubunu seç.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final updated = await widget.controller.api.saveProfile(
        fullName: name,
        usageType: _usageType!,
        professionGroup: _professionGroup!,
      );
      await widget.controller.applyAuthenticatedUser(updated);
    } on ApiException catch (e) {
      setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(
        title: const Text('İlk hesap kurulumu'),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => widget.controller.logout(),
            child: const Text('Çıkış'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            maxWidth: 520,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Hesabını 3 adımda tamamla',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Başlamak için yalnızca aşağıdaki üç bilgi gerekli. Sonradan Profil bölümünden güncelleyebilirsin.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    if (_errorText != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: t.critBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: t.critBorder),
                        ),
                        child: Text(
                          _errorText!,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: t.critText),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      key: const Key('onb_full_name_field'),
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'İsim Soyisim',
                        hintText: 'Örn. Ahmet Yılmaz',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text('Kullanım tipi', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: AppConfig.usageTypes.map((type) {
                        final selected = _usageType == type;
                        return ChoiceChip(
                          key: Key('onb_usage_$type'),
                          label: Text(type),
                          selected: selected,
                          side: BorderSide(
                            color: selected ? t.accentText : t.controlBorder,
                          ),
                          onSelected: (_) => setState(() => _usageType = type),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    Text('Meslek grubu', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AppConfig.professionGroups.map((group) {
                        final selected = _professionGroup == group;
                        return ChoiceChip(
                          key: Key('onb_prof_$group'),
                          label: Text(group),
                          selected: selected,
                          side: BorderSide(
                            color: selected ? t.accentText : t.controlBorder,
                          ),
                          onSelected: (_) => setState(() => _professionGroup = group),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('onb_submit_btn'),
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: t.onAccent,
                              ),
                            )
                          : const Text('Kaydet ve devam et'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
