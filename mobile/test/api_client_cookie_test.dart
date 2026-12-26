import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/screens/admin_screen.dart';
import 'package:isi_kaybi_v2/services/api_client.dart';
import 'package:isi_kaybi_v2/services/session_storage.dart';

void main() {
  test('parses ik_session from Set-Cookie, sends Cookie header, and clears on 401', () async {
    final storage = InMemorySessionStorage();
    var unauthorizedCalls = 0;
    String? seenCookie;

    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/v2/auth/login/verify-otp') {
        return http.Response(
          jsonEncode({
            'authenticated': true,
            'next_step': 'home',
            'user': {
              'id': 'usr_1',
              'email': 'test@example.com',
              'role': 'user',
              'onboarding_completed': true,
              'theme_preference': 'system',
            },
          }),
          200,
          headers: {
            'content-type': 'application/json',
            'set-cookie': 'ik_session=secret_tok_123; HttpOnly; Path=/; SameSite=Lax',
          },
        );
      }
      if (req.url.path == '/api/v2/projects') {
        seenCookie = req.headers['cookie'];
        return http.Response(
          jsonEncode({'items': [], 'total': 0}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (req.url.path == '/api/v2/auth/me') {
        return http.Response(
          jsonEncode({
            'error': {'code': 'UNAUTHORIZED', 'message': 'Oturum yok.', 'details': {}},
          }),
          401,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 404);
    });

    final api = ApiClient(
      baseUrl: 'http://127.0.0.1:8082',
      storage: storage,
      httpClient: mockHttp,
      onUnauthorized: () => unauthorizedCalls++,
    );

    final verifyRes = await api.verifyLoginOtp('chal_1234567890', '123456');
    expect(verifyRes['authenticated'], true);
    expect(await storage.readToken(), 'secret_tok_123');

    await api.listProjects();
    expect(seenCookie, 'ik_session=secret_tok_123');

    await expectLater(
      () => api.getMe(),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.code, 'code', 'UNAUTHORIZED'),
      ),
    );
    expect(await storage.readToken(), isNull);
    expect(unauthorizedCalls, 1);
  });

  test('parses Retry-After on 429 and remaining_attempts on 422', () async {
    final storage = InMemorySessionStorage();
    final mockHttp = MockClient((req) async {
      if (req.url.path == '/api/v2/auth/resend-code') {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'OTP_RESEND_COOLDOWN',
              'message': 'Yeni kod için bekleyin.',
              'details': {'retry_after_seconds': 42},
            },
          }),
          429,
          headers: {'content-type': 'application/json', 'retry-after': '42'},
        );
      }
      return http.Response(
        jsonEncode({
          'error': {
            'code': 'OTP_INVALID',
            'message': 'Kod geçersiz.',
            'details': {'remaining_attempts': 3},
          },
        }),
        422,
        headers: {'content-type': 'application/json'},
      );
    });

    final api = ApiClient(
      baseUrl: 'http://127.0.0.1:8082',
      storage: storage,
      httpClient: mockHttp,
    );

    await expectLater(
      () => api.resendCode('a@b.com', 'login_otp'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 42),
      ),
    );

    await expectLater(
      () => api.verifyEmail('a@b.com', '000000'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.remainingAttempts, 'remainingAttempts', 3),
      ),
    );
  });

  test('extractSessionCookie handles multiple cookies and deletion', () {
    expect(
      ApiClient.extractSessionCookie('foo=bar; Path=/, ik_session=abc-123; HttpOnly; Path=/'),
      'abc-123',
    );
    expect(
      ApiClient.extractSessionCookie('ik_session=; Max-Age=0; Path=/'),
      '',
    );
    expect(
      ApiClient.extractSessionCookie('other=value; Path=/'),
      isNull,
    );
  });

  test('AppConfig.validateApiBaseUrl enforces HTTPS for non-loopback hosts', () {
    expect(AppConfig.validateApiBaseUrl('http://127.0.0.1:8082/'), 'http://127.0.0.1:8082');
    expect(AppConfig.validateApiBaseUrl('http://localhost:8082'), 'http://localhost:8082');
    expect(AppConfig.validateApiBaseUrl('http://10.0.2.2:8082'), 'http://10.0.2.2:8082');
    expect(AppConfig.validateApiBaseUrl('https://api.isikaybi.com/'), 'https://api.isikaybi.com');

    expect(
      () => AppConfig.validateApiBaseUrl('http://api.isikaybi.com'),
      throwsA(isA<StateError>()),
    );
    expect(
      () => AppConfig.validateApiBaseUrl('http://192.168.1.10:8082'),
      throwsA(isA<StateError>()),
    );
    expect(
      () => ApiClient(baseUrl: 'http://example.com', storage: InMemorySessionStorage()),
      throwsA(isA<StateError>()),
    );
  });

  test('checkGoogleStart handles 302 redirect cleanly without fake success and preserves 503', () async {
    final storage = InMemorySessionStorage();
    var return302 = true;
    final mockHttp = MockClient((req) async {
      expect(req.followRedirects, isFalse);
      if (return302) {
        return http.Response(
          '<html><body>Redirecting to Google...</body></html>',
          302,
          headers: {'location': 'https://accounts.google.com/o/oauth2/v2/auth'},
        );
      }
      return http.Response(
        jsonEncode({
          'error': {
            'code': 'GOOGLE_OAUTH_NOT_CONFIGURED',
            'message': 'Google OAuth istemci bilgileri henüz tanımlanmadı.',
            'details': {},
          },
        }),
        503,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final api = ApiClient(
      baseUrl: 'http://127.0.0.1:8082',
      storage: storage,
      httpClient: mockHttp,
    );

    await expectLater(
      () => api.checkGoogleStart('login'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 302)
            .having((e) => e.code, 'code', 'GOOGLE_OAUTH_BROWSER_REQUIRED')
            .having((e) => e.message, 'message', contains('desteklenmiyor')),
      ),
    );

    return302 = false;
    await expectLater(
      () => api.checkGoogleStart('register'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 503)
            .having((e) => e.code, 'code', 'GOOGLE_OAUTH_NOT_CONFIGURED'),
      ),
    );
  });

  test('escapeAdminEmailHtml escapes HTML special characters safely', () {
    expect(
      escapeAdminEmailHtml('<a href="x">Merhaba & \'test\'</a>'),
      '&lt;a href=&quot;x&quot;&gt;Merhaba &amp; &#39;test&#39;&lt;/a&gt;',
    );
  });
}
