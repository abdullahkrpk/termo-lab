import 'package:flutter/material.dart';

import '../engine/rust_engine_ffi.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../services/session_storage.dart';
import '../theme/app_theme.dart';

enum AppStage { loading, auth, onboarding, main }

class AppController extends ChangeNotifier {
  AppController({
    required this.api,
    required this.storage,
    RustEngineFfi? engine,
  }) : _engine = engine {
    api.onUnauthorized = handleUnauthorized;
  }

  final ApiClient api;
  final SessionStorage storage;
  RustEngineFfi? _engine;

  AppStage _stage = AppStage.loading;
  ThemeMode _themeMode = ThemeMode.system;
  UserProfile? _user;
  int _unreadCount = 0;
  List<NotificationItem> _criticalBanners = const [];
  List<SettlementInfo> _settlements = const [];
  List<MaterialInfo> _materials = const [];
  String? _bootError;

  AppStage get stage => _stage;
  ThemeMode get themeMode => _themeMode;
  UserProfile? get user => _user;
  int get unreadCount => _unreadCount;
  List<NotificationItem> get criticalBanners => _criticalBanners;
  List<SettlementInfo> get settlements => _settlements;
  List<MaterialInfo> get materials => _materials;
  String? get bootError => _bootError;

  RustEngineFfi get engine {
    _engine ??= RustEngineFfi();
    return _engine!;
  }

  Future<void> bootstrap() async {
    _stage = AppStage.loading;
    _bootError = null;
    notifyListeners();

    final cachedTheme = await storage.readThemePreference();
    if (cachedTheme != null) {
      _themeMode = AppTheme.parseMode(cachedTheme);
      notifyListeners();
    }

    _loadReferenceDataFromRust();

    try {
      final profile = await api.getMe();
      await applyAuthenticatedUser(profile);
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        _user = null;
        _stage = AppStage.auth;
        notifyListeners();
      } else {
        _bootError = e.message;
        _stage = AppStage.auth;
        notifyListeners();
      }
    } catch (_) {
      _stage = AppStage.auth;
      notifyListeners();
    }
  }

  void _loadReferenceDataFromRust() {
    if (_settlements.isNotEmpty && _materials.isNotEmpty) return;
    try {
      final ref = engine.reference();
      final sList = (ref['settlements'] as List<dynamic>? ?? const []);
      final mList = (ref['materials'] as List<dynamic>? ?? const []);
      _settlements = sList
          .map((e) => SettlementInfo.fromJson(e as Map<String, dynamic>))
          .toList();
      _materials = mList
          .map((e) => MaterialInfo.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Reference data can still be retried lazily when opening calc/tools.
    }
  }

  void ensureReferenceLoaded() {
    if (_settlements.isEmpty || _materials.isEmpty) {
      _loadReferenceDataFromRust();
      notifyListeners();
    }
  }

  Future<void> applyAuthenticatedUser(UserProfile profile) async {
    _user = profile;
    _themeMode = AppTheme.parseMode(profile.themePreference);
    await storage.writeThemePreference(profile.themePreference);
    _stage = profile.onboardingCompleted ? AppStage.main : AppStage.onboarding;
    notifyListeners();
    if (profile.onboardingCompleted) {
      await refreshNotifications();
    }
  }

  Future<void> refreshNotifications() async {
    if (_user == null) return;
    try {
      final res = await api.getNotifications();
      _unreadCount = res.unreadCount;
      _criticalBanners = res.criticalBanners;
      notifyListeners();
    } catch (_) {}
  }

  void updateNotificationState({
    int? unreadCount,
    List<NotificationItem>? criticalBanners,
  }) {
    if (unreadCount != null) _unreadCount = unreadCount;
    if (criticalBanners != null) _criticalBanners = criticalBanners;
    notifyListeners();
  }

  Future<String?> setThemeMode(ThemeMode mode) async {
    final serialized = AppTheme.serializeMode(mode);
    _themeMode = mode;
    await storage.writeThemePreference(serialized);
    notifyListeners();
    if (_user != null) {
      try {
        _user = await api.updatePreferences(themePreference: serialized);
        notifyListeners();
      } on ApiException catch (e) {
        return e.message;
      } catch (_) {
        return 'Tema tercihi sunucuya kaydedilemedi.';
      }
    }
    return null;
  }

  Future<void> updateUser(UserProfile profile) async {
    _user = profile;
    _themeMode = AppTheme.parseMode(profile.themePreference);
    await storage.writeThemePreference(profile.themePreference);
    if (_stage == AppStage.onboarding && profile.onboardingCompleted) {
      _stage = AppStage.main;
    }
    notifyListeners();
  }

  void handleUnauthorized() {
    _user = null;
    _unreadCount = 0;
    _criticalBanners = const [];
    _stage = AppStage.auth;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.logout();
    } finally {
      handleUnauthorized();
    }
  }

  Future<void> logoutAll() async {
    try {
      await api.logoutAll();
    } finally {
      handleUnauthorized();
    }
  }
}
