import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/engine/rust_engine_ffi.dart';
import 'package:isi_kaybi_v2/screens/auth_screens.dart';
import 'package:isi_kaybi_v2/screens/main_shell.dart';
import 'package:isi_kaybi_v2/services/api_client.dart';
import 'package:isi_kaybi_v2/services/session_storage.dart';
import 'package:isi_kaybi_v2/state/app_controller.dart';
import 'package:isi_kaybi_v2/theme/app_theme.dart';
import 'package:isi_kaybi_v2/theme/app_tokens.dart';
import 'package:isi_kaybi_v2/widgets/common_widgets.dart';

AppController controller() {
  final storage = InMemorySessionStorage();
  final client = MockClient((req) async {
    final filtered = req.url.queryParameters.containsKey('q');
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'items': [
            if (!filtered)
              for (var i = 1; i <= 3; i++)
                {'name': 'Bölüm $i', 'id': '$i', 'province': 'Afyonkarahisar'},
          ],
        }),
      ),
      200,
    );
  });
  return AppController(
    api: ApiClient(storage: storage, httpClient: client),
    storage: storage,
  );
}

void main() {
  void viewport(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
  }

  test('All metric text has AA contrast in both themes', () {
    for (final t in [AppTokens.light, AppTokens.dark]) {
      for (final color in [
        AppTokens.metricLabel,
        AppTokens.metricValue,
        AppTokens.metricAccent,
      ]) {
        expect(
          (color.computeLuminance() + .05) /
              (t.metricBackground.computeLuminance() + .05),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  testWidgets('Tablet: two columns and full-width final project', (
    tester,
  ) async {
    viewport(tester, const Size(1280, 900));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(controller: controller()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    Rect card(int n) => tester.getRect(
      find.ancestor(of: find.text('Bölüm $n'), matching: find.byType(Card)),
    );
    expect(card(1).top, card(2).top);
    expect(card(3).left, card(1).left);
    expect(card(3).right, card(2).right);
    expect(
      tester.getCenter(find.byKey(const Key('home_new_calc_btn'))).dy,
      tester.getCenter(find.byType(TextField)).dy,
    );
  });

  testWidgets('Phone: no matches is distinct from an empty account', (
    tester,
  ) async {
    viewport(tester, const Size(320, 720));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MainShell(controller: controller()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('Eşleşen proje yok'), findsOneWidget);
    expect(find.text('Henüz kayıtlı projen yok'), findsNothing);
    await tester.ensureVisible(find.text('Filtreleri temizle'));
    await tester.tap(find.text('Filtreleri temizle'));
    await tester.pumpAndSettle();
    expect(find.text('3 proje'), findsOneWidget);
    expect(find.text('Bölüm 1'), findsOneWidget);
  });

  testWidgets('Six OTP fields fit 320dp and keep 44dp touch areas', (
    tester,
  ) async {
    viewport(tester, const Size(320, 720));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: OtpCodeInput(onCompleted: (_) {}, onResend: () async => 60),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextField), findsNWidgets(6));
    expect(
      tester.getSize(find.byType(TextField).first).width,
      greaterThanOrEqualTo(44),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Password and visibility do not carry into registration', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AuthFlowScreen(controller: controller()),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('login_password_field')),
      'example',
    );
    await tester.tap(find.byTooltip('Şifreyi göster'));
    await tester.pumpAndSettle();
    final link = find.byKey(const Key('go_register_btn'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.byKey(const Key('register_password_field')),
    );
    expect(field.controller!.text, isEmpty);
    expect(field.obscureText, isTrue);
  });

  test(
    'Only the configured API receives requests; redirects cannot set a session',
    () async {
      final storage = InMemorySessionStorage();
      bool? follows;
      final api = ApiClient(
        storage: storage,
        httpClient: MockClient((req) async {
          follows = req.followRedirects;
          return http.Response(
            '',
            302,
            headers: {
              'location': 'https://example.org/',
              'set-cookie': 'ik_session=ignored; Path=/',
            },
          );
        }),
      );
      await expectLater(api.listProjects(), throwsA(isA<ApiException>()));
      expect(follows, isFalse);
      expect(await storage.readToken(), isNull);
    },
  );

  test('Reject API base URLs containing userinfo, query or fragment', () {
    for (final url in [
      'https://user@example.org',
      'https://example.org?q=1',
      'https://example.org#x',
    ]) {
      expect(() => AppConfig.validateApiBaseUrl(url), throwsStateError);
    }
  });

  test(
    'Invalid numeric input is a typed error before any native calculation',
    () {
      final engine = RustEngineFfi();
      expect(
        () => engine.runTool('boiler', {'value': double.infinity}),
        throwsA(
          isA<RustEngineException>().having(
            (e) => e.code,
            'code',
            'INVALID_INPUT',
          ),
        ),
      );
    },
  );

  test('Reject non-finite numbers even inside nested native responses', () {
    expect(
      () => RustEngineFfi.decodeResponse(
        '{"ok":true,"data":{"rooms":[{"x":1e999}]}}',
      ),
      throwsA(
        isA<RustEngineException>().having(
          (e) => e.code,
          'code',
          'ENGINE_INVALID_ENVELOPE',
        ),
      ),
    );
  });
}
