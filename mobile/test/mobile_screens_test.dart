import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/screens/main_shell.dart';
import 'package:isi_kaybi_v2/services/api_client.dart';
import 'package:isi_kaybi_v2/services/session_storage.dart';
import 'package:isi_kaybi_v2/state/app_controller.dart';
import 'package:isi_kaybi_v2/theme/app_theme.dart';
import 'package:isi_kaybi_v2/widgets/common_widgets.dart';
import 'package:isi_kaybi_v2/widgets/heat_section.dart';

// Optional local previews: flutter test --dart-define=CAPTURE_MOBILE=true
Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_MOBILE')) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const Key('preview')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final file = File('build/mobile-previews/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
        .load();
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'koyu' : 'acik';
    testWidgets('Phone $mode: empty account and all eight native results', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final storage = InMemorySessionStorage();
      final controller = AppController(
        api: ApiClient(
          storage: storage,
          httpClient: MockClient(
            (req) async => http.Response('{"items":[]}', 200),
          ),
        ),
        storage: storage,
      );
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('preview'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.dark : AppTheme.light,
            home: MainShell(controller: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 proje'), findsOneWidget);
      expect(find.text('Yeni Hesap Başlat'), findsOneWidget);
      expect(find.byType(HeatSection), findsOneWidget);
      await capture(tester, 'projeler-$mode');
      await tester.tap(find.text('Araçlar'));
      await tester.pumpAndSettle();
      for (final id in [
        'radiator',
        'pipe',
        'pressure-pump',
        'ufh',
        'heat-pump',
        'natural-gas',
        'boiler',
        'u-value',
      ]) {
        final chip = find.byKey(Key('tool_chip_$id'));
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pumpAndSettle();
        final run = find.byKey(const Key('tool_run_btn'));
        await tester.ensureVisible(run);
        await tester.tap(run);
        await tester.pumpAndSettle();
        expect(find.byType(ResultMetric), findsOneWidget, reason: id);
        expect(find.text(AppConfig.disclaimer), findsOneWidget);
        await tester.ensureVisible(find.text(AppConfig.disclaimer));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: id);
        if (id == 'radiator') await capture(tester, 'radyator-$mode');
      }
    });
  }
}
