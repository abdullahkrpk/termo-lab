import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';

/// Escapes HTML special characters for safe custom email body rendering.
String escapeAdminEmailHtml(String input) {
  return input
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}

/// Stage 5: Admin Control Panel (strictly RBAC `role == 'admin'`).
/// 4 tabs: Bildirimler (+ kritik banner), Özel E-posta (opt-in), Destek Talepleri, E-posta Logları.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  // Tab 1: Notifications
  String _notifTarget = 'all';
  String _notifPriority = 'normal';
  final _notifTargetValCtrl = TextEditingController();
  final _notifTitleCtrl = TextEditingController();
  final _notifBodyCtrl = TextEditingController();
  bool _notifBusy = false;

  // Tab 2: Custom Email (opt-in)
  String _mailTarget = 'all';
  final _mailTargetValCtrl = TextEditingController();
  final _mailSubjectCtrl = TextEditingController();
  final _mailBodyCtrl = TextEditingController();
  bool _mailBusy = false;

  // Tab 3: Support Tickets
  bool _ticketsLoading = false;
  String? _ticketsError;
  List<SupportTicket> _tickets = const [];

  // Tab 4: Email Logs
  bool _logsLoading = false;
  String? _logsError;
  List<EmailLogItem> _logs = const [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _loadTickets();
    _loadLogs();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _notifTargetValCtrl.dispose();
    _notifTitleCtrl.dispose();
    _notifBodyCtrl.dispose();
    _mailTargetValCtrl.dispose();
    _mailSubjectCtrl.dispose();
    _mailBodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendNotification() async {
    if (_notifTitleCtrl.text.trim().isEmpty || _notifBodyCtrl.text.trim().isEmpty) {
      showAppSnackbar(context, 'Başlık ve mesaj alanlarını doldur.', isError: true);
      return;
    }
    setState(() => _notifBusy = true);
    try {
      final res = await widget.controller.api.adminSendNotification(
        targetType: _notifTarget,
        targetValue: _notifTarget == 'all' ? null : _notifTargetValCtrl.text,
        title: _notifTitleCtrl.text,
        bodyText: _notifBodyCtrl.text,
        priority: _notifPriority,
      );
      _notifTitleCtrl.clear();
      _notifBodyCtrl.clear();
      await widget.controller.refreshNotifications();
      if (mounted) {
        showAppSnackbar(
          context,
          'Bildirim gönderildi (${res['recipient_count'] ?? 0} alıcı).',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _notifBusy = false);
    }
  }

  Future<void> _sendCustomEmail() async {
    if (_mailSubjectCtrl.text.trim().isEmpty || _mailBodyCtrl.text.trim().isEmpty) {
      showAppSnackbar(context, 'Konu ve içerik alanlarını doldur.', isError: true);
      return;
    }
    setState(() => _mailBusy = true);
    try {
      final text = _mailBodyCtrl.text.trim();
      final escapedHtml = escapeAdminEmailHtml(text).replaceAll('\n', '<br>');
      final res = await widget.controller.api.adminSendEmail(
        targetType: _mailTarget,
        targetValue: _mailTarget == 'all' ? null : _mailTargetValCtrl.text,
        subject: _mailSubjectCtrl.text,
        bodyHtml: '<p>$escapedHtml</p>',
        bodyText: text,
      );
      _mailSubjectCtrl.clear();
      _mailBodyCtrl.clear();
      await _loadLogs();
      if (mounted) {
        showAppSnackbar(
          context,
          'Gönderildi: ${res['sent_count'] ?? 0}, İzin kapalı atlanan: ${res['skipped_opt_out'] ?? 0}.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _mailBusy = false);
    }
  }

  Future<void> _loadTickets() async {
    setState(() {
      _ticketsLoading = true;
      _ticketsError = null;
    });
    try {
      final list = await widget.controller.api.adminGetTickets();
      if (mounted) {
        setState(() {
          _tickets = list;
          _ticketsLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _ticketsError = e.message;
          _ticketsLoading = false;
        });
      }
    }
  }

  Future<void> _updateTicketStatus(SupportTicket ticket, String newStatus) async {
    try {
      await widget.controller.api.adminUpdateTicket(ticket.id, status: newStatus);
      await _loadTickets();
      if (mounted) showAppSnackbar(context, 'Talep durumu güncellendi.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    }
  }

  Future<void> _loadLogs() async {
    setState(() {
      _logsLoading = true;
      _logsError = null;
    });
    try {
      final list = await widget.controller.api.adminGetEmailLogs();
      if (mounted) {
        setState(() {
          _logs = list;
          _logsLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _logsError = e.message;
          _logsLoading = false;
        });
      }
    }
  }

  Widget _targetSelector({
    required String value,
    required ValueChanged<String> onChanged,
    required TextEditingController valueCtrl,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: value,
          decoration: const InputDecoration(labelText: 'Hedef kitle'),
          items: const [
            DropdownMenuItem(value: 'all', child: Text('Tüm kullanıcılar')),
            DropdownMenuItem(value: 'usage_type', child: Text('Kullanım tipi')),
            DropdownMenuItem(value: 'profession_group', child: Text('Meslek grubu')),
            DropdownMenuItem(value: 'user', child: Text('Tek kullanıcı (e-posta / ID)')),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
        if (value == 'usage_type') ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: AppConfig.usageTypes.contains(valueCtrl.text)
                ? valueCtrl.text
                : AppConfig.usageTypes.first,
            decoration: const InputDecoration(labelText: 'Kullanım tipi seç'),
            items: AppConfig.usageTypes
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) {
              if (v != null) valueCtrl.text = v;
            },
          ),
        ] else if (value == 'profession_group') ...[
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: AppConfig.professionGroups.contains(valueCtrl.text)
                ? valueCtrl.text
                : AppConfig.professionGroups.first,
            decoration: const InputDecoration(labelText: 'Meslek grubu seç'),
            items: AppConfig.professionGroups
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: (v) {
              if (v != null) valueCtrl.text = v;
            },
          ),
        ] else if (value == 'user') ...[
          const SizedBox(height: 10),
          TextField(
            controller: valueCtrl,
            decoration: const InputDecoration(
              labelText: 'Kullanıcı e-postası veya ID',
              hintText: 'ornek@domain.com',
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (widget.controller.user?.isAdmin != true) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: EmptyStateCard(
            icon: Icons.lock_outline,
            title: 'Yetkisiz erişim',
            subtitle: 'Kontrol paneli yalnızca yönetici hesaplarına açıktır.',
          ),
        ),
      );
    }

    return Column(
      children: [
        Material(
          color: t.surface,
          child: TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: t.accentText,
            unselectedLabelColor: t.textSecondary,
            indicatorColor: t.accent,
            tabs: const [
              Tab(text: 'Bildirimler'),
              Tab(text: 'Özel E-posta'),
              Tab(text: 'Destek Talepleri'),
              Tab(text: 'E-posta Logları'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              // 1) Notifications
              SingleChildScrollView(
                child: ResponsiveContainer(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Bildirim veya kritik banner yayınla',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 14),
                          _targetSelector(
                            value: _notifTarget,
                            onChanged: (v) => setState(() {
                              _notifTarget = v;
                              if (v == 'usage_type') {
                                _notifTargetValCtrl.text = AppConfig.usageTypes.first;
                              } else if (v == 'profession_group') {
                                _notifTargetValCtrl.text = AppConfig.professionGroups.first;
                              }
                            }),
                            valueCtrl: _notifTargetValCtrl,
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: _notifPriority,
                            decoration: const InputDecoration(labelText: 'Öncelik'),
                            items: const [
                              DropdownMenuItem(value: 'normal', child: Text('Normal bildirim')),
                              DropdownMenuItem(
                                value: 'critical_banner',
                                child: Text('Kritik sistem banner'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _notifPriority = v);
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _notifTitleCtrl,
                            decoration: const InputDecoration(labelText: 'Başlık'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _notifBodyCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(labelText: 'Mesaj'),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _notifBusy ? null : _sendNotification,
                            child: const Text('Bildirim gönder'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // 2) Custom Email (opt-in)
              SingleChildScrollView(
                child: ResponsiveContainer(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Özel duyuru e-postası (yalnızca izinli kullanıcılar)',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Yalnız email_marketing_opt_in açık olan kullanıcılara gönderilir; kapalı olanlar otomatik atlanır.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 14),
                          _targetSelector(
                            value: _mailTarget,
                            onChanged: (v) => setState(() {
                              _mailTarget = v;
                              if (v == 'usage_type') {
                                _mailTargetValCtrl.text = AppConfig.usageTypes.first;
                              } else if (v == 'profession_group') {
                                _mailTargetValCtrl.text = AppConfig.professionGroups.first;
                              }
                            }),
                            valueCtrl: _mailTargetValCtrl,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _mailSubjectCtrl,
                            decoration: const InputDecoration(labelText: 'E-posta konusu'),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _mailBodyCtrl,
                            maxLines: 5,
                            decoration: const InputDecoration(labelText: 'E-posta içeriği'),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _mailBusy ? null : _sendCustomEmail,
                            child: const Text('Özel e-posta gönder'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // 3) Support Tickets
              RefreshIndicator(
                onRefresh: _loadTickets,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_ticketsLoading)
                      const SkeletonCardList(count: 3)
                    else if (_ticketsError != null)
                      ErrorStateCard(message: _ticketsError!, onRetry: _loadTickets)
                    else if (_tickets.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.support_agent_outlined,
                        title: 'Destek talebi yok',
                        subtitle: 'Kullanıcılardan gelen hata ve destek bildirimleri burada görünür.',
                      )
                    else
                      ..._tickets.map((ticket) {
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
                                          ticket.subject,
                                          style: Theme.of(context).textTheme.titleMedium,
                                        ),
                                      ),
                                      DropdownButton<String>(
                                        value: ticket.status,
                                        underline: const SizedBox.shrink(),
                                        items: const [
                                          DropdownMenuItem(value: 'open', child: Text('Açık')),
                                          DropdownMenuItem(
                                            value: 'in_progress',
                                            child: Text('İnceleniyor'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'resolved',
                                            child: Text('Çözüldü'),
                                          ),
                                          DropdownMenuItem(value: 'closed', child: Text('Kapalı')),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) _updateTicketStatus(ticket, v);
                                        },
                                      ),
                                    ],
                                  ),
                                  if (ticket.email != null)
                                    Text(
                                      '${ticket.email} · ${ticket.category}',
                                      style: Theme.of(context).textTheme.bodySmall,
                                    ),
                                  const SizedBox(height: 8),
                                  Text(ticket.message, style: Theme.of(context).textTheme.bodyMedium),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
              // 4) Email Logs
              RefreshIndicator(
                onRefresh: _loadLogs,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_logsLoading)
                      const SkeletonCardList(count: 3)
                    else if (_logsError != null)
                      ErrorStateCard(message: _logsError!, onRetry: _loadLogs)
                    else if (_logs.isEmpty)
                      const EmptyStateCard(
                        icon: Icons.mail_outline,
                        title: 'E-posta kaydı yok',
                        subtitle: 'Gönderilen sistem ve duyuru e-postaları burada listelenir.',
                      )
                    else
                      ..._logs.map((log) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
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
                                          log.templateName,
                                          style: Theme.of(context).textTheme.titleMedium,
                                        ),
                                      ),
                                      Text(
                                        log.status,
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                              color: log.status == 'failed'
                                                  ? t.dangerText
                                                  : t.success,
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    log.recipientEmail,
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                  if (log.subject != null)
                                    Text(log.subject!, style: Theme.of(context).textTheme.bodySmall),
                                  if (log.createdAt != null)
                                    Text(
                                      log.createdAt!,
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            fontFeatures: kTabularFigures,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
