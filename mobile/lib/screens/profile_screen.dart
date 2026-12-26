import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';
import '../widgets/legal_documents_sheet.dart';

/// Stage 4: Profile Screen with 4 complete sections:
/// 1) Kişisel Bilgiler, 2) Ayarlar, 3) Rehber & Destek, 4) Çıkış Yap.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Section 1: Personal Info
  final _nameCtrl = TextEditingController();
  String _usageType = AppConfig.usageTypes.first;
  String _professionGroup = AppConfig.professionGroups.first;
  bool _savingProfile = false;

  // Section 2: Settings (Change Password & Delete Account)
  final _curPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _delConfirmCtrl = TextEditingController();
  final _delPassCtrl = TextEditingController();
  bool _busySettings = false;

  // Section 3: Guide & Support
  Map<String, dynamic>? _guideData;
  String _ticketCategory = 'bug';
  final _ticketSubjectCtrl = TextEditingController();
  final _ticketMsgCtrl = TextEditingController();
  bool _sendingTicket = false;
  List<SupportTicket> _myTickets = const [];

  @override
  void initState() {
    super.initState();
    _syncFromUser();
    _loadGuideAndTickets();
  }

  void _syncFromUser() {
    final u = widget.controller.user;
    if (u == null) return;
    _nameCtrl.text = u.fullName ?? '';
    if (u.usageType != null && AppConfig.usageTypes.contains(u.usageType)) {
      _usageType = u.usageType!;
    }
    if (u.professionGroup != null &&
        AppConfig.professionGroups.contains(u.professionGroup)) {
      _professionGroup = u.professionGroup!;
    }
  }

  Future<void> _loadGuideAndTickets() async {
    try {
      final raw = await rootBundle.loadString('assets/guide_content.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (mounted) setState(() => _guideData = decoded);
    } catch (_) {}
    try {
      final tickets = await widget.controller.api.getMyTickets();
      if (mounted) setState(() => _myTickets = tickets);
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _curPassCtrl.dispose();
    _newPassCtrl.dispose();
    _delConfirmCtrl.dispose();
    _delPassCtrl.dispose();
    _ticketSubjectCtrl.dispose();
    _ticketMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePersonalInfo() async {
    setState(() => _savingProfile = true);
    try {
      final updated = await widget.controller.api.saveProfile(
        fullName: _nameCtrl.text.trim(),
        usageType: _usageType,
        professionGroup: _professionGroup,
      );
      await widget.controller.updateUser(updated);
      if (mounted) showAppSnackbar(context, 'Kişisel bilgilerin güncellendi.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _updatePref({bool? marketing, bool? inApp}) async {
    try {
      final updated = await widget.controller.api.updatePreferences(
        emailMarketingOptIn: marketing,
        inAppNotificationsEnabled: inApp,
      );
      await widget.controller.updateUser(updated);
      if (mounted) showAppSnackbar(context, 'Bildirim tercihlerin kaydedildi.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    }
  }

  Future<void> _changePassword() async {
    if (_curPassCtrl.text.isEmpty || _newPassCtrl.text.length < 8) {
      showAppSnackbar(
        context,
        'Mevcut şifreni ve en az 8 karakterli yeni şifreni gir.',
        isError: true,
      );
      return;
    }
    setState(() => _busySettings = true);
    try {
      await widget.controller.api.changePassword(
        currentPassword: _curPassCtrl.text,
        newPassword: _newPassCtrl.text,
      );
      widget.controller.handleUnauthorized();
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busySettings = false);
    }
  }

  Future<void> _deleteAccount() async {
    setState(() => _busySettings = true);
    try {
      await widget.controller.api.deleteAccount(
        confirmPhrase: _delConfirmCtrl.text.trim(),
        password: _delPassCtrl.text,
      );
      widget.controller.handleUnauthorized();
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busySettings = false);
    }
  }

  Future<void> _submitTicket() async {
    if (_ticketSubjectCtrl.text.trim().isEmpty ||
        _ticketMsgCtrl.text.trim().isEmpty) {
      showAppSnackbar(context, 'Başlık ve mesaj alanlarını doldur.', isError: true);
      return;
    }
    setState(() => _sendingTicket = true);
    try {
      await widget.controller.api.createSupportTicket(
        category: _ticketCategory,
        subject: _ticketSubjectCtrl.text,
        message: _ticketMsgCtrl.text,
      );
      _ticketSubjectCtrl.clear();
      _ticketMsgCtrl.clear();
      final tickets = await widget.controller.api.getMyTickets();
      if (mounted) {
        setState(() => _myTickets = tickets);
        showAppSnackbar(context, 'Destek talebin yönetici paneline iletildi.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _sendingTicket = false);
    }
  }

  static String _categoryLabel(String raw) {
    switch (raw) {
      case 'bug':
        return 'Hata bildirimi';
      case 'support':
        return 'Destek talebi';
      case 'feature':
        return 'Özellik önerisi';
      default:
        return 'Diğer';
    }
  }

  static String _statusLabel(String raw) {
    switch (raw) {
      case 'open':
        return 'Açık';
      case 'in_progress':
        return 'İnceleniyor';
      case 'resolved':
        return 'Çözüldü';
      case 'closed':
        return 'Kapatıldı';
      default:
        return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final user = widget.controller.user;
    if (user == null) return const SizedBox.shrink();

    final guideSections = (_guideData?['guide_sections'] as List<dynamic>? ?? const []);
    final faqs = (_guideData?['faq'] as List<dynamic>? ?? const []);

    return SingleChildScrollView(
      child: ResponsiveContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: t.accentSoft,
                      foregroundColor: t.accentText,
                      child: Text(user.initials),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName ?? user.email,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(user.email, style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 1. Kişisel Bilgiler
            Card(
              child: ExpansionTile(
                key: const Key('profile_personal_tile'),
                initiallyExpanded: true,
                leading: const Icon(Icons.person_outline),
                title: const Text('1. Kişisel Bilgiler'),
                iconColor: t.textSecondary,
                collapsedIconColor: t.textSecondary,
                textColor: t.textPrimary,
                collapsedTextColor: t.textPrimary,
                childrenPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'İsim Soyisim'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _usageType,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kullanım tipi'),
                    items: AppConfig.usageTypes
                        .map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _usageType = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _professionGroup,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Meslek grubu'),
                    items: AppConfig.professionGroups
                        .map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _professionGroup = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _savingProfile ? null : _savePersonalInfo,
                      child: const Text('Bilgileri kaydet'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2. Ayarlar
            Card(
              child: ExpansionTile(
                key: const Key('profile_settings_tile'),
                leading: const Icon(Icons.tune_outlined),
                title: const Text('2. Ayarlar'),
                iconColor: t.textSecondary,
                collapsedIconColor: t.textSecondary,
                textColor: t.textPrimary,
                collapsedTextColor: t.textPrimary,
                childrenPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Tema tercihi', style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.light, label: Text('Açık')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Koyu')),
                      ButtonSegment(value: ThemeMode.system, label: Text('Sistem')),
                    ],
                    selected: {widget.controller.themeMode},
                    onSelectionChanged: (set) async {
                      if (set.isNotEmpty) {
                        final err = await widget.controller.setThemeMode(set.first);
                        if (err != null && context.mounted) {
                          showAppSnackbar(context, err, isError: true);
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Uygulama içi bildirimler'),
                    value: user.inAppNotificationsEnabled,
                    onChanged: (v) => _updatePref(inApp: v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Duyuru ve bilgilendirme e-postaları'),
                    subtitle: const Text(
                      'Güvenlik, kayıt, giriş doğrulama kodu ve şifre sıfırlama mailleri kapatılamaz.',
                    ),
                    value: user.emailMarketingOptIn,
                    onChanged: (v) => _updatePref(marketing: v),
                  ),
                  Divider(color: t.border, height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Şifre değiştir', style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _curPassCtrl,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(labelText: 'Mevcut şifre'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _newPassCtrl,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(labelText: 'Yeni şifre (en az 8 karakter)'),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _busySettings ? null : _changePassword,
                      child: const Text('Şifreyi güncelle'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busySettings ? null : () => widget.controller.logoutAll(),
                      icon: const Icon(Icons.devices_outlined, size: 18),
                      label: const Text('Tüm cihazlardan çıkış yap'),
                    ),
                  ),
                  Divider(color: t.border, height: 28),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: t.critBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: t.critBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Hesabı kalıcı olarak sil',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: t.critText),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Bu işlem geri alınamaz. Onaylamak için HESABIMI SIL yaz ve şifreni gir.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: t.critText),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _delConfirmCtrl,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: const InputDecoration(
                            labelText: 'Onay metni (HESABIMI SIL)',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _delPassCtrl,
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: const InputDecoration(labelText: 'Şifren'),
                        ),
                        const SizedBox(height: 10),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: t.danger,
                            foregroundColor: t.onDanger,
                          ),
                          onPressed: _busySettings ? null : _deleteAccount,
                          child: const Text('Hesabı sil'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. Rehber & Destek
            Card(
              child: ExpansionTile(
                key: const Key('profile_guide_tile'),
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('3. Rehber & Destek'),
                iconColor: t.textSecondary,
                collapsedIconColor: t.textSecondary,
                textColor: t.textPrimary,
                collapsedTextColor: t.textPrimary,
                childrenPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  if (guideSections.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Kullanım kılavuzu ve TS 825 / TS 2164 özeti',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...guideSections.map((raw) {
                      final sec = raw as Map<String, dynamic>;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sec['title']?.toString() ?? '',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              sec['body']?.toString() ?? '',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  if (faqs.isNotEmpty) ...[
                    Divider(color: t.border, height: 24),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Sık sorulan sorular (${faqs.length})',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...faqs.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final item = entry.value as Map<String, dynamic>;
                      return Padding(
                        key: Key('profile_faq_$idx'),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['q']?.toString() ?? '',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item['a']?.toString() ?? '',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                  Divider(color: t.border, height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Yasal Metinler (${AppConfig.activeTermsVersion})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    key: const Key('profile_read_terms_btn'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.description_outlined),
                    title: const Text('Kullanım Sözleşmesi ve KVKK Aydınlatma Metni'),
                    subtitle: const Text('Tam metni uygulama içinde görüntüle'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showLegalDocumentSheet(context),
                  ),
                  Divider(color: t.border, height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Destek / Hata Bildir',
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _ticketCategory,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Konu'),
                    items: const [
                      DropdownMenuItem(value: 'bug', child: Text('Hata bildirimi')),
                      DropdownMenuItem(value: 'support', child: Text('Destek talebi')),
                      DropdownMenuItem(value: 'feature', child: Text('Özellik önerisi')),
                      DropdownMenuItem(value: 'other', child: Text('Diğer')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _ticketCategory = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _ticketSubjectCtrl,
                    decoration: const InputDecoration(labelText: 'Başlık'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _ticketMsgCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Mesajın'),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _sendingTicket ? null : _submitTicket,
                      child: const Text('Talebi gönder'),
                    ),
                  ),
                  if (_myTickets.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Gönderdiğin talepler (${_myTickets.length})',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontFeatures: kTabularFigures,
                            ),
                      ),
                    ),
                    ..._myTickets.map(
                      (tk) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(tk.subject),
                        subtitle: Text(
                          '${_categoryLabel(tk.category)} · ${_statusLabel(tk.status)}',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 4. Çıkış Yap
            Card(
              child: ListTile(
                key: const Key('profile_logout_btn'),
                minVerticalPadding: 14,
                leading: Icon(Icons.logout, color: t.dangerText),
                title: Text(
                  '4. Çıkış Yap',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(color: t.dangerText),
                ),
                onTap: () => widget.controller.logout(),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
