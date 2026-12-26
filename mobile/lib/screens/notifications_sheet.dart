import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';

class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({super.key, required this.controller});

  final AppController controller;

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  bool _loading = true;
  String? _error;
  List<NotificationItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.controller.api.getNotifications();
      widget.controller.updateNotificationState(
        unreadCount: res.unreadCount,
        criticalBanners: res.criticalBanners,
      );
      if (mounted) {
        setState(() {
          _items = res.items;
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _markOne(NotificationItem item) async {
    if (item.isRead) return;
    try {
      final unread = await widget.controller.api.markNotificationRead(item.id);
      widget.controller.updateNotificationState(unreadCount: unread);
      await _load();
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    }
  }

  Future<void> _markAll() async {
    try {
      await widget.controller.api.markAllNotificationsRead();
      widget.controller.updateNotificationState(unreadCount: 0);
      await _load();
      if (mounted) showAppSnackbar(context, 'Tüm bildirimler okundu işaretlendi.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        builder: (context, scrollCtrl) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Bildirimler',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: _items.any((n) => !n.isRead) ? _markAll : null,
                      child: const Text('Tümünü okundu işaretle'),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      tooltip: 'Kapat',
                    ),
                  ],
                ),
              ),
              Divider(color: t.border),
              Expanded(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: SkeletonCardList(count: 3),
                      )
                    : _error != null
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: ErrorStateCard(message: _error!, onRetry: _load),
                          )
                        : _items.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: EmptyStateCard(
                                  icon: Icons.notifications_none_outlined,
                                  title: 'Bildirimin yok',
                                  subtitle: 'Sistem duyuruları ve güncellemeler burada listelenir.',
                                ),
                              )
                            : ListView.separated(
                                controller: scrollCtrl,
                                padding: const EdgeInsets.all(16),
                                itemCount: _items.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 10),
                                itemBuilder: (context, idx) {
                                  final item = _items[idx];
                                  return Card(
                                    color: item.isCritical ? t.critBg : t.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: item.isCritical
                                            ? t.critBorder
                                            : (item.isRead ? t.border : t.accent),
                                      ),
                                    ),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () => _markOne(item),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                if (!item.isRead)
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    margin: const EdgeInsets.only(right: 8),
                                                    decoration: BoxDecoration(
                                                      color: item.isCritical
                                                          ? t.danger
                                                          : t.accent,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                Expanded(
                                                  child: Text(
                                                    item.title,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleMedium
                                                        ?.copyWith(
                                                          color: item.isCritical
                                                              ? t.critText
                                                              : t.textPrimary,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              item.body,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                    color: item.isCritical
                                                        ? t.critText
                                                        : t.textSecondary,
                                                  ),
                                            ),
                                            if (item.createdAt != null) ...[
                                              const SizedBox(height: 8),
                                              Text(
                                                item.createdAt!,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(fontFeatures: kTabularFigures),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          );
        },
      ),
    );
  }
}
