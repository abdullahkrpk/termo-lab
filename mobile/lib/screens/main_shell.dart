import 'dart:async';

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import '../theme/app_tokens.dart';
import '../widgets/common_widgets.dart';
import '../widgets/heat_section.dart';
import 'admin_screen.dart';
import 'calc_wizard_screen.dart';
import 'notifications_sheet.dart';
import 'profile_screen.dart';
import 'quick_tools_screen.dart';

/// Stage 3 Main Shell with Top Bar (Notification Bell + Badge, Critical Banner, Profile Avatar),
/// Projects Tab (0 fake projects), 8 Quick Tools, Profile, and RBAC Admin Panel.
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  bool _loadingProjects = true;
  String? _projectsError;
  List<ProjectSummary> _projects = const [];
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;
  String _selectedProvince = '';
  List<String> _provinces = const [];
  int _requestId = 0;

  bool get _filtered =>
      _selectedProvince.isNotEmpty || _searchCtrl.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _requestId++;
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), _loadProjects);
  }

  Future<void> _loadProjects() async {
    if (!mounted) return;
    _searchDebounce?.cancel();
    final requestId = ++_requestId;
    setState(() {
      _loadingProjects = true;
      _projectsError = null;
    });
    try {
      final list = await widget.controller.api.listProjects(
        query: _searchCtrl.text,
        province: _selectedProvince.isEmpty ? null : _selectedProvince,
      );
      if (mounted && requestId == _requestId) {
        setState(() {
          _projects = list;
          if (!_filtered) {
            _provinces =
                list
                    .map((p) => p.province)
                    .whereType<String>()
                    .where((s) => s.isNotEmpty)
                    .toSet()
                    .toList()
                  ..sort();
          }
          _loadingProjects = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _projectsError = e.message;
          _loadingProjects = false;
        });
      }
    }
  }

  Future<void> _openWizard({String? projectId}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CalcWizardScreen(
          controller: widget.controller,
          projectId: projectId,
        ),
      ),
    );
    if (mounted) {
      await _loadProjects();
    }
  }

  Future<void> _duplicateProject(ProjectSummary p) async {
    try {
      await widget.controller.api.duplicateProject(p.id);
      await _loadProjects();
      if (mounted) showAppSnackbar(context, '${p.name} çoğaltıldı.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    }
  }

  Future<void> _deleteProject(ProjectSummary p) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Projeyi sil'),
        content: Text(
          '${p.name} ve tüm mahal/hesap kayıtları kalıcı olarak silinecek. Devam etmek istiyor musun?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.tokens.danger,
              foregroundColor: context.tokens.onDanger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.controller.api.deleteProject(p.id);
      await _loadProjects();
      if (mounted) showAppSnackbar(context, '${p.name} silindi.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackbar(context, e.message, isError: true);
    }
  }

  void _openNotifications() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => NotificationsSheet(controller: widget.controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final user = widget.controller.user;
    final isAdmin = user?.isAdmin == true;
    final banners = widget.controller.criticalBanners;
    final unread = widget.controller.unreadCount;

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.folder_outlined),
        selectedIcon: Icon(Icons.folder),
        label: 'Projeler',
      ),
      const NavigationDestination(
        icon: Icon(Icons.calculate_outlined),
        selectedIcon: Icon(Icons.calculate),
        label: 'Araçlar',
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Profil',
      ),
      if (isAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings),
          label: 'Kontrol',
        ),
    ];

    final safeIndex = _tabIndex.clamp(0, destinations.length - 1);
    final isWide = MediaQuery.sizeOf(context).width >= 1024;

    final bodyContent = Column(
      children: [
        // Non-dismissible critical admin banner strip
        if (banners.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: t.critBg,
              border: Border(bottom: BorderSide(color: t.critBorder)),
            ),
            child: Row(
              children: [
                Icon(Icons.campaign_outlined, size: 18, color: t.critText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${banners.first.title}: ${banners.first.body}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: t.critText,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: safeIndex == 0
              ? _buildProjectsTab(context)
              : safeIndex == 1
              ? QuickToolsScreen(controller: widget.controller)
              : safeIndex == 2
              ? ProfileScreen(controller: widget.controller)
              : AdminScreen(controller: widget.controller),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                'assets/images/termolab_logo.png',
                width: 26,
                height: 26,
                fit: BoxFit.cover,
                semanticLabel: 'TermoLab logosu',
              ),
            ),
            const SizedBox(width: 8),
            const Flexible(
              child: Text('TermoLab', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('topbar_notifications_btn'),
            onPressed: _openNotifications,
            tooltip: unread == 0
                ? 'Bildirimler'
                : 'Bildirimler, $unread okunmamış',
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_outlined),
                if (unread > 0)
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: t.danger,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        style: TextStyle(
                          color: t.onDanger,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          fontFeatures: kTabularFigures,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              key: const Key('topbar_profile_avatar'),
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _tabIndex = 2),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: t.accentSoft,
                  foregroundColor: t.accentText,
                  child: Text(
                    user?.initials ?? 'IK',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  extended: true,
                  backgroundColor: t.surface,
                  selectedIndex: safeIndex,
                  onDestinationSelected: (idx) =>
                      setState(() => _tabIndex = idx),
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.folder_outlined),
                      selectedIcon: Icon(Icons.folder),
                      label: Text('Projeler'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.calculate_outlined),
                      selectedIcon: Icon(Icons.calculate),
                      label: Text('Araçlar'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: Icon(Icons.person),
                      label: Text('Profil'),
                    ),
                    if (isAdmin)
                      const NavigationRailDestination(
                        icon: Icon(Icons.admin_panel_settings_outlined),
                        selectedIcon: Icon(Icons.admin_panel_settings),
                        label: Text('Kontrol'),
                      ),
                  ],
                ),
                VerticalDivider(width: 1, color: t.border),
                Expanded(child: bodyContent),
              ],
            )
          : bodyContent,
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: safeIndex,
              onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
              destinations: destinations,
            ),
    );
  }

  Widget _buildProjectsTab(BuildContext context) {
    final t = context.tokens;
    final showFilters = _filtered || _projects.isNotEmpty;
    final search = TextField(
      controller: _searchCtrl,
      decoration: InputDecoration(
        hintText: 'Proje veya konum ara',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Aramayı temizle',
                onPressed: () {
                  _searchCtrl.clear();
                  _loadProjects();
                },
              ),
      ),
      onChanged: _onSearchChanged,
      onSubmitted: (_) => _loadProjects(),
    );
    final province = DropdownButtonFormField<String>(
      key: ValueKey(_selectedProvince),
      isExpanded: true,
      initialValue: _selectedProvince,
      decoration: const InputDecoration(labelText: 'İl'),
      items: [
        const DropdownMenuItem(value: '', child: Text('Tümü')),
        for (final p in _provinces)
          DropdownMenuItem(
            value: p,
            child: Text(p, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) {
        _selectedProvince = v ?? '';
        _loadProjects();
      },
    );
    final create = FilledButton.icon(
      key: const Key('home_new_calc_btn'),
      onPressed: () => _openWizard(),
      icon: const Icon(Icons.add, size: 20),
      label: const Text('Yeni Hesap Başlat', textAlign: TextAlign.center),
    );

    return RefreshIndicator(
      onRefresh: _loadProjects,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final wide = width >= 720;
                  final inline =
                      wide && MediaQuery.textScalerOf(context).scale(15) <= 18;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          Text(
                            'Projelerin',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (!_loadingProjects && _projectsError == null)
                            Text(
                              '${_projects.length} ${_filtered ? 'sonuç' : 'proje'}',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(fontFeatures: kTabularFigures),
                            ),
                        ],
                      ),
                      if (showFilters) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(child: search),
                            if (_provinces.isNotEmpty && width >= 460) ...[
                              const SizedBox(width: 12),
                              SizedBox(width: 180, child: province),
                            ],
                            if (inline) ...[
                              const SizedBox(width: 12),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: width * .36,
                                ),
                                child: create,
                              ),
                            ],
                          ],
                        ),
                        if (_provinces.isNotEmpty && width < 460) ...[
                          const SizedBox(height: 12),
                          province,
                        ],
                        if (!inline) ...[const SizedBox(height: 12), create],
                      ],
                      const SizedBox(height: 16),
                      if (_loadingProjects)
                        const SkeletonCardList(count: 3)
                      else if (_projectsError != null)
                        ErrorStateCard(
                          message: _projectsError!,
                          onRetry: _loadProjects,
                        )
                      else if (_projects.isEmpty && _filtered)
                        EmptyStateCard(
                          icon: Icons.search_off,
                          title: 'Eşleşen proje yok',
                          subtitle: 'Aramayı veya il seçimini değiştir.',
                          actionLabel: 'Filtreleri temizle',
                          onAction: () {
                            _searchCtrl.clear();
                            _selectedProvince = '';
                            _loadProjects();
                          },
                        )
                      else if (_projects.isEmpty)
                        EmptyStateCard(
                          illustration: const HeatSection(),
                          title: 'Henüz kayıtlı projen yok',
                          subtitle:
                              'TS 825 / TS 2164 ısı kaybı ve radyatör hesabı için ilk projeni oluştur.',
                          actionLabel: 'Yeni Hesap Başlat',
                          onAction: () => _openWizard(),
                        )
                      else
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: _projects.indexed.map((entry) {
                            final (i, p) = entry;
                            final single =
                                i == _projects.length - 1 && i.isEven;
                            return SizedBox(
                              width: wide && !single ? (width - 12) / 2 : width,
                              child: Card(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () => _openWizard(projectId: p.id),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                p.name,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.titleMedium,
                                              ),
                                            ),
                                            PopupMenuButton<String>(
                                              onSelected: (action) {
                                                if (action == 'dup') {
                                                  _duplicateProject(p);
                                                } else if (action == 'del') {
                                                  _deleteProject(p);
                                                }
                                              },
                                              itemBuilder: (_) => const [
                                                PopupMenuItem(
                                                  value: 'dup',
                                                  child: Text('Çoğalt'),
                                                ),
                                                PopupMenuItem(
                                                  value: 'del',
                                                  child: Text('Sil'),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 12,
                                          runSpacing: 4,
                                          children: [
                                            Text(
                                              p.displayLocation,
                                              style: Theme.of(
                                                context,
                                              ).textTheme.bodyMedium,
                                            ),
                                            if (p.designTempC != null)
                                              Text(
                                                '${p.designTempC!.toStringAsFixed(0)} °C',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      color: t.accentText,
                                                      fontFeatures:
                                                          kTabularFigures,
                                                    ),
                                              ),
                                            Text(
                                              p.regime,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    fontFeatures:
                                                        kTabularFigures,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
