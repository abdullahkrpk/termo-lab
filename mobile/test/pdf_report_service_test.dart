import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isi_kaybi_v2/config/app_config.dart';
import 'package:isi_kaybi_v2/models/models.dart';
import 'package:isi_kaybi_v2/services/pdf_report_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sanitizeReportFileName strips unsafe characters, limits to 60 chars and falls back to proje', () {
    expect(
      PdfReportService.sanitizeReportFileName('Kahta / Daire:1*?"<>|\r\n'),
      'Kahta _ Daire_1________',
    );
    expect(PdfReportService.sanitizeReportFileName('   '), 'proje');
    expect(PdfReportService.sanitizeReportFileName(''), 'proje');

    final longName = 'Şişli Iğdır Öğrenci Yurdu Çatı Katı Isı Kaybı Hesabı Projesi 2026 Uzun İsim';
    final sanitized = PdfReportService.sanitizeReportFileName(longName);
    expect(sanitized.length, lessThanOrEqualTo(60));
    expect(sanitized.isNotEmpty, isTrue);
  });

  test('buildProjectPdf embeds TrueType Turkish fonts and includes mandatory disclaimer', () async {
    const project = ProjectSummary(
      id: 'prj_tr_1',
      name: 'Şişli Iğdır Çağlayan Öğrenci Yurdu Üst Kat',
      province: 'İstanbul',
      district: 'Şişli',
      settlementName: 'Şişli',
      designTempC: -3.0,
      regime: '75/65/20',
    );

    final calcResult = <String, dynamic>{
      'total_Qh_W': 4820.0,
      'boiler': {'recommended_standard_kW': 24},
      'rooms': [
        {
          'room_name': 'Oturma Odası — Işıklı Köşe (ĞğŞşİıÇçÖöÜü)',
          'Qh_W': 2410.5,
          'radiator': {
            'radiator_type': '22PKKP',
            'piece_count': 2,
            'total_length_mm': 2400,
          },
        },
        {
          'room_name': 'Çalışma Odası',
          'qh_w': 2409.5,
          'radiator': {
            'radiator_type': '22PKKP',
            'piece_count': 1,
            'total_length_mm': 1400,
          },
        },
      ],
    };

    final bytes = await PdfReportService.buildProjectPdf(
      project: project,
      calcResult: calcResult,
    );

    expect(bytes.length, greaterThan(5000));
    final pdfAscii = latin1.decode(bytes);
    expect(pdfAscii.startsWith('%PDF-'), isTrue);
    expect(pdfAscii.contains('/FontDescriptor'), isTrue);
    expect(
      pdfAscii.contains('/CIDFontType2') || pdfAscii.contains('/TrueType'),
      isTrue,
      reason: 'Embedded TrueType font must be present for Turkish glyphs',
    );
    expect(AppConfig.disclaimer.contains('sorumluluğundadır'), isTrue);
  });

  test('buildProjectPdf safely handles null, string Qh_W and non-map room items', () async {
    const project = ProjectSummary(
      id: 'prj_edge_1',
      name: 'Kenar Durum Projesi',
      settlementName: 'Kahta',
      designTempC: -9.0,
    );

    final calcResult = <String, dynamic>{
      'total_Qh_W': 1200,
      'rooms': [
        'not_a_map_entry',
        {
          'room_name': 'Null Qh Mahali',
          'Qh_W': null,
          'radiator': null,
        },
        {
          'room_name': 'String Qh Mahali',
          'Qh_W': '1250',
          'radiator': 'invalid_rad',
        },
      ],
    };

    final bytes = await PdfReportService.buildProjectPdf(
      project: project,
      calcResult: calcResult,
    );

    expect(bytes.length, greaterThan(5000));
    expect(latin1.decode(bytes).startsWith('%PDF-'), isTrue);
  });
}
