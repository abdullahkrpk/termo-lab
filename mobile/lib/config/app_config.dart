class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8082',
  );

  static const Set<String> _loopbackHosts = {
    '127.0.0.1',
    'localhost',
    '10.0.2.2',
  };

  /// Validates that non-loopback API URLs strictly use HTTPS.
  /// Throws [StateError] for insecure non-loopback HTTP or malformed URLs.
  static String validateApiBaseUrl(String url) {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw StateError('Geçersiz API adresi.');
    }
    if (uri.scheme == 'http' &&
        !_loopbackHosts.contains(uri.host.toLowerCase())) {
      throw StateError('Yerel test dışındaki API adresleri HTTPS olmalıdır.');
    }
    return trimmed;
  }

  static bool isLocalTestUrl(String url) =>
      _loopbackHosts.contains(Uri.parse(url).host);

  static const googleUnavailable =
      'Google ile giriş bu mobil sürümde henüz desteklenmiyor. E-postanla giriş yapabilirsin.';

  /// Centralized thermal unit conversion constants (verified against Rust engine).
  static const double wToKcalPerHour = 0.859845;
  static const double kcalPerHourToW = 1.163;

  static const String activeTermsVersion = 'v1.0-2026-12';

  static const String disclaimer =
      'Ön hesaplama sonucudur, nihai onay yetkili mühendisin sorumluluğundadır.';

  static const List<String> usageTypes = ['Ticari', 'Bireysel'];

  static const List<String> professionGroups = [
    'Makina Mühendisi',
    'Tesisat Ustası / Tekniker',
    'Mimar / İnşaat',
    'Firma / Taahhüt',
    'Öğrenci / Akademik',
    'Diğer',
  ];

  static const List<String> elementSymbols = [
    'DD',
    'İD',
    'Ta',
    'Dö',
    'TP',
    'ÇP',
    'ÇCP',
    'İK',
    'DK',
    'BK',
  ];

  static const List<String> radiatorRegimes = [
    '90/70/20',
    '75/65/20',
    '70/55/20',
    '55/45/20',
  ];

  static const Set<String> flaggedDistricts = {
    'Kahta',
    'Bozcaada',
    'Kuşadası',
    'Yunak',
  };

  /// Yerel geliştirmede Rust DLL'nin beklendiği konum. Depoda işletim-sistemi
  /// ve kullanıcı özeline bağlı olduğu için burada sabit bir Windows yolu
  /// tutulmaz; derleme ortamında `ISI_ENGINE_LIB` üzerinden belirlenir.
  static const String windowsTestDllPath = '';
}
