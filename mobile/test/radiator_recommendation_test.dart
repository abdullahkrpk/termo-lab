import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isi_kaybi_v2/screens/calc_wizard_screen.dart';
import 'package:isi_kaybi_v2/services/api_client.dart';
import 'package:isi_kaybi_v2/services/session_storage.dart';
import 'package:isi_kaybi_v2/state/app_controller.dart';
import 'package:isi_kaybi_v2/theme/app_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  testWidgets(
    'Sonuç adımında toplam radyatör önerisi ve mahal bazlı ölçü/kapasite görünür',
    (tester) async {
      final storage = InMemorySessionStorage();
      final mockHttp = MockClient((req) async {
        if (req.url.path == '/api/v2/catalog') {
          return _json({
            'settlements': [
              {
                'name': 'Ankara',
                'design_temp_c': -12.0,
                'suggested_temp_c': -12.0,
                'windy_region': false,
                'flagged': false,
              },
            ],
            'materials': const [],
          });
        }
        if (req.url.path == '/api/v2/projects/prj_rad_1' &&
            req.method == 'GET') {
          return _json({
            'project': {
              'id': 'prj_rad_1',
              'name': 'Radyatör Test Projesi',
              'province': 'Ankara',
              'district': 'Ankara',
              'settlement_name': 'Ankara',
              'design_temp_c': -12.0,
              'windy_region': false,
              'operation_mode': 1,
              'total_floors': 1,
              'regime': '75/65/20',
            },
            'rooms': [
              {
                'id': 'rm_1',
                'name': 'Salon',
                'indoor_temp_c': 20.0,
              },
            ],
            'elements': [
              {
                'id': 'el_1',
                'room_id': 'rm_1',
                'symbol': 'DD',
                'width_m': 4.0,
                'height_m': 2.8,
                'u_value': 0.55,
                'direction': 'K',
              },
            ],
          });
        }
        if (req.url.path == '/api/v2/projects/prj_rad_1' &&
            req.method == 'PATCH') {
          return _json({
            'id': 'prj_rad_1',
            'name': 'Radyatör Test Projesi',
            'province': 'Ankara',
            'district': 'Ankara',
            'settlement_name': 'Ankara',
            'design_temp_c': -12.0,
            'windy_region': false,
            'operation_mode': 1,
            'total_floors': 1,
            'regime': '75/65/20',
          });
        }
        if (req.url.path == '/api/v2/projects/prj_rad_1/calculate' &&
            req.method == 'POST') {
          return _json({
            'snapshot_id': 'snap_1',
            'result': {
              'total_Qh_W': 2450.0,
              'boiler': {'recommended_standard_kW': 24},
              'rooms': [
                {
                  'room_name': 'Salon',
                  'Qh_W': 2450.0,
                  'radiator': {
                    'radiator_type': '22PKKP',
                    'height_mm': 600,
                    'piece_count': 2,
                    'piece_length_mm': 1200,
                    'total_length_mm': 2400,
                    'installed_capacity_W': 2680.0,
                    'bom': {
                      'radiator_valves': 2,
                      'lockshield_valves': 2,
                      'air_vent_plug_sets': 2,
                      'wall_brackets': 4,
                    },
                  },
                },
              ],
            },
          });
        }
        return _json({}, 404);
      });

      final controller = AppController(
        api: ApiClient(storage: storage, httpClient: mockHttp),
        storage: storage,
      );

      tester.view.physicalSize = const Size(420, 960);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CalcWizardScreen(controller: controller, projectId: 'prj_rad_1'),
        ),
      );
      await tester.pumpAndSettle();

      // 2. Mahaller sekmesine geç ve Rust motoru ile hesapla
      await tester.tap(find.byKey(const Key('wizard_step_tab_1')));
      await tester.pumpAndSettle();
      final calcBtn = find.text('Rust motoru ile hesapla');
      await tester.ensureVisible(calcBtn);
      await tester.tap(calcBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('wizard_radiator_summary_card')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Radyatör Önerisi ve Toplam Metraj (EN 442)'),
        findsOneWidget,
      );
      expect(find.textContaining('2.40 m (2400 mm)'), findsOneWidget);
      expect(
        find.textContaining('Önerilen radyatör: 22PKKP · 2 × (600 × 1200 mm)'),
        findsOneWidget,
      );
      expect(find.textContaining('Kurulu güç: 2680 W'), findsOneWidget);
      expect(find.textContaining('2 purjör/tapa'), findsWidgets);
    },
  );
}
