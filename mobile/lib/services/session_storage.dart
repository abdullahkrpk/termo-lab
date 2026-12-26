import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure persistence for `ik_session` cookie token and local theme cache.
/// Never writes `ik_session` to SharedPreferences or logs.
abstract class SessionStorage {
  Future<String?> readToken();
  Future<void> writeToken(String token);
  Future<void> deleteToken();
  Future<String?> readThemePreference();
  Future<void> writeThemePreference(String preference);
}

class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static const String _kSessionKey = 'ik_session_cookie_v2';
  static const String _kThemeKey = 'ik_theme_pref_v2';

  final FlutterSecureStorage _storage;

  @override
  Future<String?> readToken() => _storage.read(key: _kSessionKey);

  @override
  Future<void> writeToken(String token) =>
      _storage.write(key: _kSessionKey, value: token);

  @override
  Future<void> deleteToken() => _storage.delete(key: _kSessionKey);

  @override
  Future<String?> readThemePreference() => _storage.read(key: _kThemeKey);

  @override
  Future<void> writeThemePreference(String preference) =>
      _storage.write(key: _kThemeKey, value: preference);
}

class InMemorySessionStorage implements SessionStorage {
  String? _token;
  String? _theme;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async {
    _token = token;
  }

  @override
  Future<void> deleteToken() async {
    _token = null;
  }

  @override
  Future<String?> readThemePreference() async => _theme;

  @override
  Future<void> writeThemePreference(String preference) async {
    _theme = preference;
  }
}
