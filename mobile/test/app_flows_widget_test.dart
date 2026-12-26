import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/main.dart';
import 'package:isi_kaybi_v2/models/models.dart';
import 'package:isi_kaybi_v2/screens/calc_wizard_screen.dart';
import 'package:isi_kaybi_v2/screens/profile_screen.dart';
import 'package:isi_kaybi_v2/screens/quick_tools_screen.dart';
import 'package:isi_kaybi_v2/services/api_client.dart';
import 'package:isi_kaybi_v2/services/session_storage.dart';
import 'package:isi_kaybi_v2/state/app_controller.dart';
import 'package:isi_kaybi_v2/theme/app_theme.dart';
import 'package:isi_kaybi_v2/theme/app_tokens.dart';
import 'package:isi_kaybi_v2/widgets/common_widgets.dart';

/// UTF-8 JSON response helper: keeps Turkish payloads readable for the client.
http.Response jsonResponse(
  Object body,
  int statusCode, {
  Map<String, String>? headers,
}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: {'content-type': 'application/json; charset=utf-8', ...?headers},
  );
}

void main() {
  double channel(int v) {
    final c = v / 255.0;
    return c <= 0.03928
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  double luminance(Color c) {
    return 0.2126 * channel((c.r * 255).round()) +
        0.7152 * channel((c.g * 255).round()) +
        0.0722 * channel((c.b * 255).round());
  }

  double contrast(Color a, Color b) {
    final l1 = luminance(a);
    final l2 = luminance(b);
    final hi = l1 > l2 ? l1 : l2;
    final lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  test(
    'Stitch canvas, slate and accessible copper tokens match mobile palette',
    () {
      final light = AppTokens.light;
      final dark = AppTokens.dark;

      expect(light.bg, const Color(0xFFF6F7F9));
      expect(light.surface, const Color(0xFFFFFFFF));
      expect(light.surface2, const Color(0xFFF1F5F9));
      expect(light.surface3, const Color(0xFFE7E9EE));
      expect(light.border, const Color(0xFFE2E8F0));
      expect(light.borderStrong, const Color(0xFFCBD5E1));
      expect(light.controlBorder, const Color(0xFF8A919C));
      expect(light.switchTrack, const Color(0xFF7C8490));
      expect(light.textPrimary, const Color(0xFF0F172A));
      expect(light.textSecondary, const Color(0xFF334155));
      expect(light.focusRing, const Color(0xFFEA580C));
      expect(light.textMuted, const Color(0xFF5D6470));
      expect(light.accent, const Color(0xFFC2410C));
      expect(light.accentHover, const Color(0xFFA83809));
      expect(light.accentText, const Color(0xFFB03A0A));
      expect(light.onAccent, const Color(0xFFFFFFFF));
      expect(light.danger, const Color(0xFFB3261E));
      expect(light.dangerText, const Color(0xFFA3221B));
      expect(light.onDanger, const Color(0xFFFFFFFF));
      expect(light.success, const Color(0xFF176B3C));
      expect(light.info, const Color(0xFF1554B5));
      expect(light.warnBg, const Color(0xFFFDF0DC));
      expect(light.warnText, const Color(0xFF7A4A00));
      expect(light.warnBorder, const Color(0xFFEBD5AE));
      expect(light.critBg, const Color(0xFFFCE8E6));
      expect(light.critText, const Color(0xFFA3221B));
      expect(light.critBorder, const Color(0xFFF2C1BC));

      expect(dark.bg, const Color(0xFF0F1115));
      expect(dark.surface, const Color(0xFF171A1F));
      expect(dark.surface2, const Color(0xFF1F232A));
      expect(dark.surface3, const Color(0xFF232830));
      expect(dark.border, const Color(0xFF2B3038));
      expect(dark.borderStrong, const Color(0xFF3C434D));
      expect(dark.controlBorder, const Color(0xFF5E6672));
      expect(dark.switchTrack, const Color(0xFF5E6672));
      expect(dark.textPrimary, const Color(0xFFF0F2F5));
      expect(dark.textSecondary, const Color(0xFFBCC2CB));
      expect(dark.textMuted, const Color(0xFF9BA3AE));
      expect(dark.accent, const Color(0xFFF46A2E));
      expect(dark.accentHover, const Color(0xFFE05A22));
      expect(dark.accentText, const Color(0xFFFF9A66));
      expect(dark.onAccent, const Color(0xFF1C0B02));
      expect(dark.danger, const Color(0xFFC0342B));
      expect(dark.dangerText, const Color(0xFFFF9C94));
      expect(dark.onDanger, const Color(0xFFFFFFFF));
      expect(dark.success, const Color(0xFF4CC38A));
      expect(dark.info, const Color(0xFF7EB3FF));
      expect(dark.warnBg, const Color(0xFF2B2113));
      expect(dark.warnText, const Color(0xFFF5C67B));
      expect(dark.warnBorder, const Color(0xFF4A3A1E));
      expect(dark.critBg, const Color(0xFF2E1A17));
      expect(dark.critText, const Color(0xFFFF9C94));
      expect(dark.critBorder, const Color(0xFF5A2C26));
    },
  );

  Color alphaComposite(Color fg, Color bg) {
    final a = fg.a;
    return Color.from(
      alpha: 1.0,
      red: fg.r * a + bg.r * (1.0 - a),
      green: fg.g * a + bg.g * (1.0 - a),
      blue: fg.b * a + bg.b * (1.0 - a),
    );
  }

  test(
    'Key text pairs meet WCAG AA 4.5:1 and non-text UI pairs meet 3.0:1 in Light and Dark',
    () {
      final themes = {
        'Light': (AppTokens.light, AppTheme.light),
        'Dark': (AppTokens.dark, AppTheme.dark),
      };
      for (final entry in themes.entries) {
        final t = entry.value.$1;
        final theme = entry.value.$2;
        final pairs = <String, (Color, Color)>{
          'text-primary/bg': (t.textPrimary, t.bg),
          'text-primary/surface': (t.textPrimary, t.surface),
          'text-secondary/bg': (t.textSecondary, t.bg),
          'text-muted/bg': (t.textMuted, t.bg),
          'accent-text/surface': (t.accentText, t.surface),
          'on-accent/accent': (t.onAccent, t.accent),
          'on-danger/danger': (t.onDanger, t.danger),
          'warn-text/warn-bg': (t.warnText, t.warnBg),
          'crit-text/crit-bg': (t.critText, t.critBg),
          'success/surface': (t.success, t.surface),
          'info/surface': (t.info, t.surface),
          'danger-text/surface': (t.dangerText, t.surface),
          'chip-label/selected': (
            t.accentText,
            alphaComposite(t.accentSoft, t.surface),
          ),
          'muted/surface-2': (t.textMuted, t.surface2),
        };
        for (final p in pairs.entries) {
          expect(
            contrast(p.value.$1, p.value.$2),
            greaterThanOrEqualTo(4.5),
            reason: '${entry.key} ${p.key} must meet WCAG AA 4.5:1',
          );
        }

        final inputFill = theme.inputDecorationTheme.fillColor!;
        final chipSelectedBg = alphaComposite(t.accentSoft, t.surface);
        final successSoftBg = alphaComposite(t.successSoft, t.surface);
        expect(theme.chipTheme.checkmarkColor, t.accentText);

        final nonTextPairs = <String, (Color, Color)>{
          'control-border/input-fill': (t.controlBorder, inputFill),
          'focus-ring/surface': (t.focusRing, t.surface),
          'switch-track/surface': (t.switchTrack, t.surface),
          'chip-checkmark/selected-bg': (t.accentText, chipSelectedBg),
          'success/success-soft-bg': (t.success, successSoftBg),
        };
        for (final p in nonTextPairs.entries) {
          expect(
            contrast(p.value.$1, p.value.$2),
            greaterThanOrEqualTo(3.0),
            reason: '${entry.key} ${p.key} must meet WCAG AA non-text 3.0:1',
          );
        }
      }
    },
  );

  testWidgets(
    '401 on launch opens Login (no guest) and handles Google 503 gracefully',
    (tester) async {
      final storage = InMemorySessionStorage();
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/auth/me') {
          return jsonResponse({
            'error': {
              'code': 'UNAUTHORIZED',
              'message': 'Oturum yok.',
              'details': {},
            },
          }, 401);
        }
        if (req.url.path == '/api/v2/auth/google/start') {
          return jsonResponse({
            'error': {
              'code': 'GOOGLE_OAUTH_NOT_CONFIGURED',
              'message': 'Google OAuth istemci bilgileri henüz tanımlanmadı.',
              'details': {},
            },
          }, 503);
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(IsiKaybiApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('Giriş yap'), findsWidgets);
      expect(find.text('Google ile Devam Et'), findsOneWidget);
      expect(find.textContaining('Misafir'), findsNothing);

      await tester.tap(find.byKey(const Key('login_google_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Google OAuth'), findsWidgets);
    },
  );

  testWidgets(
    'Register requires KVKK checkbox, opens 6-box OTP and distributes pasted code',
    (tester) async {
      final storage = InMemorySessionStorage();
      String? verifiedCode;
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/auth/me') {
          return jsonResponse({
            'error': {'code': 'UNAUTHORIZED', 'message': 'Oturum yok.'},
          }, 401);
        }
        if (req.url.path == '/api/v2/auth/register') {
          return jsonResponse({
            'next_step': 'verify_email',
            'email': 'yeni@ornek.com',
            'resend_cooldown_seconds': 60,
            'dev_otp': '654321',
          }, 201);
        }
        if (req.url.path == '/api/v2/auth/verify-email') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          verifiedCode = body['code'] as String?;
          return jsonResponse(
            {
              'verified': true,
              'next_step': 'onboarding',
              'user': {
                'id': 'usr_new',
                'email': 'yeni@ornek.com',
                'role': 'user',
                'onboarding_completed': false,
                'theme_preference': 'light',
              },
            },
            200,
            headers: {
              'set-cookie': 'ik_session=tok_new_user; HttpOnly; Path=/',
            },
          );
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(IsiKaybiApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('go_register_btn')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'yeni@ornek.com',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        'GucluSifre123',
      );

      // Without KVKK checkbox -> blocked locally
      await tester.ensureVisible(find.byKey(const Key('register_submit_btn')));
      await tester.tap(find.byKey(const Key('register_submit_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('KVKK'), findsWidgets);

      // Check KVKK and submit
      await tester.ensureVisible(
        find.byKey(const Key('register_terms_checkbox')),
      );
      await tester.tap(find.byKey(const Key('register_terms_checkbox')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('register_submit_btn')));
      await tester.tap(find.byKey(const Key('register_submit_btn')));
      await tester.pumpAndSettle();

      // 6 OTP boxes rendered + DEV OTP banner shown
      for (var i = 0; i < 6; i++) {
        expect(find.byKey(Key('otp_box_$i')), findsOneWidget);
      }
      expect(find.textContaining('654321'), findsOneWidget);

      // Paste 6 digits into first box -> distributes without auto-submitting;
      // user submits explicitly via "Kodu doğrula"
      await tester.enterText(find.byKey(const Key('otp_box_0')), '654321');
      await tester.pumpAndSettle();
      expect(verifiedCode, isNull);
      await tester.ensureVisible(
        find.byKey(const Key('otp_verify_submit_btn')),
      );
      await tester.tap(find.byKey(const Key('otp_verify_submit_btn')));
      await tester.pumpAndSettle();
      expect(verifiedCode, '654321');
      expect(find.text('İlk hesap kurulumu'), findsOneWidget);
      // Forbidden fields must NOT exist
      expect(find.textContaining('Firma Adı'), findsNothing);
      expect(find.textContaining('MMO'), findsNothing);
    },
  );

  testWidgets(
    'Onboarding 3 fields completes into clean empty MAIN (0 fake projects)',
    (tester) async {
      final storage = InMemorySessionStorage();
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/auth/me') {
          return jsonResponse({
            'id': 'usr_onb',
            'email': 'onb@ornek.com',
            'role': 'user',
            'onboarding_completed': false,
            'theme_preference': 'light',
          }, 200);
        }
        if (req.url.path == '/api/v2/profile') {
          return jsonResponse({
            'id': 'usr_onb',
            'email': 'onb@ornek.com',
            'role': 'user',
            'full_name': 'Ahmet Yılmaz',
            'usage_type': 'Ticari',
            'profession_group': 'Makina Mühendisi',
            'onboarding_completed': true,
            'theme_preference': 'light',
          }, 200);
        }
        if (req.url.path == '/api/v2/notifications') {
          return jsonResponse({
            'unread_count': 0,
            'critical_banners': [],
            'items': [],
          }, 200);
        }
        if (req.url.path == '/api/v2/projects') {
          return jsonResponse({'items': [], 'total': 0}, 200);
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      // Test at BlueStacks 1600x900 resolution too
      tester.view.physicalSize = const Size(1600, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(IsiKaybiApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('İlk hesap kurulumu'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('onb_full_name_field')),
        'Ahmet Yılmaz',
      );
      await tester.ensureVisible(find.byKey(const Key('onb_usage_Ticari')));
      await tester.tap(find.byKey(const Key('onb_usage_Ticari')));
      await tester.ensureVisible(
        find.byKey(const Key('onb_prof_Makina Mühendisi')),
      );
      await tester.tap(find.byKey(const Key('onb_prof_Makina Mühendisi')));
      await tester.ensureVisible(find.byKey(const Key('onb_submit_btn')));
      await tester.tap(find.byKey(const Key('onb_submit_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Henüz kayıtlı projen yok'), findsOneWidget);
      expect(find.text('Yeni Hesap Başlat'), findsWidgets);
    },
  );

  testWidgets(
    'FlaggedDistrictPanel for Kahta shows raw/suggested and approved status row',
    (tester) async {
      bool approved = false;
      final noteCtrl = TextEditingController();
      addTearDown(noteCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setLocal) => FlaggedDistrictPanel(
                settlement: const SettlementInfo(
                  name: 'Kahta',
                  designTempC: 9.0,
                  rawText: '9R',
                  isFlagged: true,
                  suggestedTempC: -9.0,
                  windyRegion: true,
                ),
                selectedTempC: -9.0,
                windyRegion: true,
                approved: approved,
                noteController: noteCtrl,
                onTempChanged: (_) {},
                onWindyChanged: (_) {},
                onApprove: () => setLocal(() => approved = true),
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Kahta'), findsOneWidget);
      expect(find.textContaining('-9 °C'), findsWidgets);
      await tester.tap(find.text('Önerilen değeri onayla'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Onaylandı'), findsOneWidget);
      expect(find.text('Önerilen değeri onayla'), findsNothing);
    },
  );

  testWidgets(
    'QuickToolsScreen runs real Rust FFI and shows non-dismissible disclaimer',
    (tester) async {
      final storage = InMemorySessionStorage();
      final controller = AppController(
        api: ApiClient(
          storage: storage,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
        storage: storage,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(body: QuickToolsScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tool_run_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Hesap sonucu'), findsOneWidget);
      expect(find.byKey(const Key('result_metric')), findsOneWidget);
      expect(find.text(AppConfig.disclaimer), findsOneWidget);
    },
  );

  testWidgets(
    'QuickToolsScreen rejects invalid numeric input and does not run engine',
    (tester) async {
      final storage = InMemorySessionStorage();
      final controller = AppController(
        api: ApiClient(
          storage: storage,
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
        storage: storage,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: QuickToolsScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('tool_rad_heat_field')),
        'abc',
      );
      await tester.tap(find.byKey(const Key('tool_run_btn')));
      await tester.pumpAndSettle();

      expect(find.textContaining('geçerli bir sayı gir'), findsOneWidget);
      expect(find.text('Hesap sonucu'), findsNothing);
    },
  );

  testWidgets(
    'CalcWizardScreen locks Step 2 for flagged Kahta even with note, resets on windy change, and surfaces auto-save error',
    (tester) async {
      final storage = InMemorySessionStorage();
      var failPatch = false;
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/projects/prj_kahta' &&
            req.method == 'GET') {
          return jsonResponse({
            'project': {
              'id': 'prj_kahta',
              'name': 'Kahta Konut',
              'province': 'Kahta',
              'district': 'Kahta',
              'settlement_name': 'Kahta',
              'design_temp_c': -9.0,
              'windy_region': true,
              'operation_mode': 1,
              'total_floors': 1,
              'regime': '75/65/20',
              'settlement_override_note': 'Önceden yazılı not',
            },
            'rooms': [],
            'elements': [],
          }, 200);
        }
        if (req.url.path == '/api/v2/projects/prj_kahta' &&
            req.method == 'PATCH') {
          if (failPatch) {
            return jsonResponse({
              'error': {
                'code': 'INTERNAL_ERROR',
                'message': 'Kayıt başarısız.',
              },
            }, 500);
          }
          return jsonResponse({
            'id': 'prj_kahta',
            'name': 'Kahta Konut',
            'province': 'Kahta',
            'district': 'Kahta',
            'settlement_name': 'Kahta',
            'design_temp_c': -9.0,
            'windy_region': true,
            'operation_mode': 1,
            'total_floors': 1,
            'regime': '75/65/20',
          }, 200);
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CalcWizardScreen(
            controller: controller,
            projectId: 'prj_kahta',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Even with existing settlement_override_note, approval must NOT be implied
      expect(find.text('Önce şüpheli ilçe onayını tamamla.'), findsOneWidget);
      expect(find.byKey(const Key('wizard_outer_windy_switch')), findsNothing);
      final nextBtn = tester.widget<FilledButton>(
        find.byKey(const Key('wizard_next_step_btn')),
      );
      expect(nextBtn.onPressed, isNull);

      // Tapping locked Step 2 tab must stay on Step 1
      await tester.tap(find.byKey(const Key('wizard_step_tab_1')));
      await tester.pumpAndSettle();
      expect(find.text('1. Konum ve proje bilgileri'), findsOneWidget);

      // Approve -> unlocks Step 2 and shows "Değiştir"
      await tester.ensureVisible(find.text('Önerilen değeri onayla'));
      await tester.tap(find.text('Önerilen değeri onayla'));
      await tester.pumpAndSettle();
      expect(find.text('Önce şüpheli ilçe onayını tamamla.'), findsNothing);
      expect(
        find.byKey(const Key('flagged_reset_approval_btn')),
        findsOneWidget,
      );

      // Toggling windy switch inside panel resets approval and re-locks Step 2
      final windySwitch = find.descendant(
        of: find.byType(FlaggedDistrictPanel),
        matching: find.byType(SwitchListTile),
      );
      failPatch = true;
      await tester.ensureVisible(windySwitch);
      await tester.tap(windySwitch);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();

      expect(find.text('Önce şüpheli ilçe onayını tamamla.'), findsOneWidget);
      expect(find.text('Kaydedilemedi — tekrar dene'), findsOneWidget);
    },
  );

  testWidgets(
    'ProfileScreen has 12dp top ExpansionTile padding, renders all 16 FAQs and Turkish ticket labels',
    (tester) async {
      final storage = InMemorySessionStorage();
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/support/tickets/mine') {
          return jsonResponse({
            'items': [
              {
                'id': 'tk_1',
                'category': 'bug',
                'subject': 'Test talebi',
                'message': 'Detay',
                'status': 'open',
              },
            ],
          }, 200);
        }
        return http.Response('{}', 200);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );
      await controller.updateUser(
        const UserProfile(
          id: 'u1',
          email: 'muhendis@ornek.com',
          role: 'user',
          onboardingCompleted: true,
          fullName: 'Ayşe Demir',
          usageType: 'Ticari',
          professionGroup: 'Makina Mühendisi',
        ),
      );

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: ProfileScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      for (final key in [
        const Key('profile_personal_tile'),
        const Key('profile_settings_tile'),
        const Key('profile_guide_tile'),
      ]) {
        final tile = tester.widget<ExpansionTile>(find.byKey(key));
        expect(tile.childrenPadding, const EdgeInsets.fromLTRB(16, 12, 16, 16));
      }

      await tester.ensureVisible(find.byKey(const Key('profile_guide_tile')));
      await tester.tap(find.byKey(const Key('profile_guide_tile')));
      await tester.pumpAndSettle();

      expect(find.text('Sık sorulan sorular (16)'), findsOneWidget);
      expect(find.byKey(const Key('profile_faq_15')), findsOneWidget);
      expect(find.text('Hata bildirimi · Açık'), findsOneWidget);
    },
  );

  testWidgets(
    'CalcWizardScreen preserves flagged approval across Step 2 room/element CRUD and completes Step 3 calculation',
    (tester) async {
      final storage = InMemorySessionStorage();
      final rooms = <Map<String, dynamic>>[];
      final elements = <Map<String, dynamic>>[];
      var confirmFlagged = false;
      double? sentAdjacentTemp;

      final projectJson = <String, dynamic>{
        'id': 'prj_kahta',
        'name': 'Kahta Konut',
        'province': 'Kahta',
        'district': 'Kahta',
        'settlement_name': 'Kahta',
        'design_temp_c': -9.0,
        'windy_region': true,
        'operation_mode': 1,
        'total_floors': 1,
        'regime': '75/65/20',
      };

      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/projects/prj_kahta' &&
            req.method == 'GET') {
          return jsonResponse({
            'project': projectJson,
            'rooms': rooms,
            'elements': elements,
          }, 200);
        }
        if (req.url.path == '/api/v2/projects/prj_kahta' &&
            req.method == 'PATCH') {
          return jsonResponse(projectJson, 200);
        }
        if (req.url.path == '/api/v2/projects/prj_kahta/rooms' &&
            req.method == 'POST') {
          final room = {
            'id': 'rm_1',
            'project_id': 'prj_kahta',
            'name': 'Salon',
            'floor_no': 1,
            'indoor_temp_c': 20.0,
            'orientation': 'K',
          };
          rooms.add(room);
          return jsonResponse(room, 201);
        }
        if (req.url.path == '/api/v2/projects/prj_kahta/rooms/rm_1/elements' &&
            req.method == 'POST') {
          final reqBody = jsonDecode(req.body) as Map<String, dynamic>;
          sentAdjacentTemp = (reqBody['adjacent_temp_c'] as num?)?.toDouble();
          final el = {
            'id': 'el_1',
            'room_id': 'rm_1',
            'symbol': 'DD',
            'gross_area_m2': 12.0,
            'deducted_area_m2': 2.0,
            'u_w_m2k': 0.53,
            'adjacent_temp_c': sentAdjacentTemp,
            'orientation': 'K',
          };
          elements.add(el);
          return jsonResponse(el, 201);
        }
        if (req.url.path == '/api/v2/projects/prj_kahta/calculate' &&
            req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          confirmFlagged = body['confirm_flagged_settlement'] == true;
          return jsonResponse({
            'result': {
              'total_Qh_W': 2450,
              'boiler': {'recommended_standard_kW': 24},
              'rooms': [
                {
                  'room_name': 'Salon',
                  'Qh_W': 2450,
                  'radiator': {
                    'radiator_type': '22PKKP',
                    'piece_count': 1,
                    'total_length_mm': 1800,
                    'bom': {
                      'radiator_valves': 1,
                      'lockshield_valves': 1,
                      'wall_brackets': 2,
                    },
                  },
                },
              ],
            },
          }, 200);
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CalcWizardScreen(
            controller: controller,
            projectId: 'prj_kahta',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Önerilen değeri onayla'));
      await tester.tap(find.text('Önerilen değeri onayla'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('wizard_next_step_btn')));
      await tester.tap(find.byKey(const Key('wizard_next_step_btn')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('İlk mahali ekle'));
      await tester.tap(find.text('İlk mahali ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ekle'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Yapı elemanı ekle'));
      await tester.tap(find.text('Yapı elemanı ekle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ekle'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('wizard_step_tab_1')),
          matching: find.byIcon(Icons.lock_outline),
        ),
        findsNothing,
      );

      await tester.ensureVisible(find.text('Rust motoru ile hesapla'));
      await tester.tap(find.text('Rust motoru ile hesapla'));
      await tester.pumpAndSettle();

      expect(sentAdjacentTemp, -9.0);
      expect(confirmFlagged, isTrue);
      expect(find.text('Toplam ısı kaybı'), findsOneWidget);
      expect(find.byKey(const Key('result_metric')), findsOneWidget);
      expect(find.text('2450 W (2.45 kW)'), findsOneWidget);
    },
  );

  testWidgets(
    'CalcWizardScreen includes 90/70/20 °C radiator regime and submits it on create',
    (tester) async {
      final storage = InMemorySessionStorage();
      Map<String, dynamic>? postedBody;

      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/reference' && req.method == 'GET') {
          return jsonResponse({
            'settlements': [
              {
                'name': 'Ankara',
                'province': 'Ankara',
                'design_temp_c': -12.0,
                'windy_region': false,
                'is_flagged': false,
              },
            ],
            'materials': const [],
          }, 200);
        }
        if (req.url.path == '/api/v2/projects' && req.method == 'POST') {
          postedBody = jsonDecode(req.body) as Map<String, dynamic>;
          return jsonResponse({
            'id': 'prj_90_70',
            'name': postedBody?['name'] ?? 'Yeni Isı Kaybı Projesi',
            'province': 'Ankara',
            'district': 'Ankara',
            'settlement_name': 'Ankara',
            'design_temp_c': -12.0,
            'windy_region': false,
            'operation_mode': 1,
            'total_floors': 1,
            'regime': postedBody?['regime'] ?? '90/70/20',
          }, 201);
        }
        return http.Response('{}', 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CalcWizardScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      final dropdownFinder = find.byKey(const Key('wizard_regime_dropdown'));
      await tester.ensureVisible(dropdownFinder);
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();

      expect(find.text('90/70/20 °C'), findsWidgets);
      await tester.tap(find.text('90/70/20 °C').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('wizard_next_step_btn')));
      await tester.tap(find.byKey(const Key('wizard_next_step_btn')));
      await tester.pumpAndSettle();

      expect(postedBody?['regime'], '90/70/20');
    },
  );
}
