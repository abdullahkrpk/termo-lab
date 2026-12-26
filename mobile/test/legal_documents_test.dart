import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/screens/auth_screens.dart';
import 'package:isi_kaybi_v2/services/api_client.dart';
import 'package:isi_kaybi_v2/services/session_storage.dart';
import 'package:isi_kaybi_v2/state/app_controller.dart';
import 'package:isi_kaybi_v2/theme/app_theme.dart';

void main() {
  testWidgets(
    'Kayıt ekranında birleşik Kullanım Sözleşmesi + KVKK metni açılır ve onaylanabilir',
    (tester) async {
      final storage = InMemorySessionStorage();
      final api = ApiClient(
        baseUrl: 'http://127.0.0.1:8082',
        storage: storage,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode({'error': {'code': 'UNAUTHORIZED', 'message': 'Giriş yapın'}}),
            401,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final controller = AppController(api: api, storage: storage);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AuthFlowScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Kayıt ekranına geç
      await tester.tap(find.text('Kayıt ol'));
      await tester.pumpAndSettle();

      // Başlangıçta onay kutusu işaretli değil
      final checkboxBefore = tester.widget<CheckboxListTile>(
        find.byKey(const Key('register_terms_checkbox')),
      );
      expect(checkboxBefore.value, isFalse);

      // Birleşik sözleşme metnini aç
      final termsBtn = find.byKey(const Key('register_read_terms_btn'));
      await tester.ensureVisible(termsBtn);
      await tester.tap(termsBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('legal_sheet_title')), findsOneWidget);
      expect(find.text('Kullanım Sözleşmesi ve KVKK Aydınlatma Metni'),
          findsOneWidget);
      expect(find.textContaining(AppConfig.activeTermsVersion), findsWidgets);
      expect(find.textContaining('BÖLÜM A — KULLANIM SÖZLEŞMESİ'),
          findsOneWidget);
      expect(find.textContaining('1. Taraflar ve Konu'), findsOneWidget);

      // Aynı metnin içinde KVKK bölümüne kaydır (sekme yok, tek akış)
      final list = find.byKey(const Key('legal_sheet_list'));
      await tester.dragUntilVisible(
        find.textContaining('BÖLÜM B — KVKK AYDINLATMA METNİ'),
        list,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('9. Veri Sorumlusu'), findsOneWidget);

      // "Okudum, onayla" ile onayla ve kapat
      await tester.tap(find.byKey(const Key('legal_sheet_accept_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('legal_sheet_title')), findsNothing);
      final checkboxAfter = tester.widget<CheckboxListTile>(
        find.byKey(const Key('register_terms_checkbox')),
      );
      expect(checkboxAfter.value, isTrue);
    },
  );
}
