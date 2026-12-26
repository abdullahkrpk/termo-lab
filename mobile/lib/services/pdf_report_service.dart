import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../config/app_config.dart';
import '../models/models.dart';

/// Builds a printable/shareable PDF report with embedded offline Turkish TrueType
/// fonts and the mandatory non-dismissible disclaimer.
class PdfReportService {
  const PdfReportService._();

  static pw.Font? _regularFont;
  static pw.Font? _boldFont;

  static Future<(pw.Font, pw.Font)> _loadFonts() async {
    _regularFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    );
    _boldFont ??= pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
    );
    return (_regularFont!, _boldFont!);
  }

  /// Sanitizes a project name for safe cross-platform PDF file naming.
  static String sanitizeReportFileName(String projectName) {
    final cleaned = projectName
        .replaceAll(RegExp(r'[<>:"/\\|?*\r\n]'), '_')
        .trim();
    if (cleaned.isEmpty) return 'proje';
    final clipped = cleaned.length > 60 ? cleaned.substring(0, 60).trim() : cleaned;
    return clipped.isEmpty ? 'proje' : clipped;
  }

  static Future<Uint8List> buildProjectPdf({
    required ProjectSummary project,
    required Map<String, dynamic> calcResult,
  }) async {
    final (regularFont, boldFont) = await _loadFonts();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: regularFont,
        bold: boldFont,
      ),
    );
    final rooms = (calcResult['rooms'] as List<dynamic>? ?? const []);
    final totalW = (calcResult['total_Qh_W'] as num?)?.toDouble() ?? 0.0;
    final totalKw = totalW / 1000.0;
    final boilerRaw = calcResult['boiler'];
    final boiler = boilerRaw is Map<String, dynamic> ? boilerRaw : null;

    int totalPieces = 0;
    int totalLengthMm = 0;
    double totalInstalledW = 0.0;
    for (final raw in rooms) {
      if (raw is! Map<String, dynamic>) continue;
      final rad = raw['radiator'];
      if (rad is! Map<String, dynamic>) continue;
      totalPieces += (rad['piece_count'] as num?)?.toInt() ?? 0;
      totalLengthMm += (rad['total_length_mm'] as num?)?.toInt() ?? 0;
      totalInstalledW += (rad['installed_capacity_W'] as num?)?.toDouble() ?? 0.0;
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            project.name,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Konum: ${project.displayLocation} | Rejim: ${project.regime}',
            style: const pw.TextStyle(fontSize: 11),
          ),
          pw.Text(
            'Toplam Isı Kaybı: ${totalW.toStringAsFixed(0)} W (${totalKw.toStringAsFixed(2)} kW)',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          if (boiler != null)
            pw.Text(
              'Önerilen Kazan / Kombi: ${boiler['recommended_standard_kW'] ?? '-'} kW',
              style: const pw.TextStyle(fontSize: 11),
            ),
          if (totalPieces > 0)
            pw.Text(
              'Radyatör Özeti: $totalPieces adet · Toplam $totalLengthMm mm${totalInstalledW > 0 ? ' · Kurulu Güç: ${totalInstalledW.toStringAsFixed(0)} W' : ''}',
              style: const pw.TextStyle(fontSize: 11),
            ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: const [
              'Mahal',
              'Qh (W)',
              'Önerilen Radyatör',
              'Toplam Boy (mm)',
              'Kurulu Güç (W)',
            ],
            data: rooms.map((raw) {
              final r = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
              final radRaw = r['radiator'];
              final rad = radRaw is Map<String, dynamic> ? radRaw : const <String, dynamic>{};
              final qhRaw = r['Qh_W'] ?? r['qh_w'];
              final qh = qhRaw is num ? qhRaw.toDouble() : 0.0;
              final rType = (rad['radiator_type'] ?? '-').toString();
              final pieces = (rad['piece_count'] as num?)?.toInt();
              final height = (rad['height_mm'] as num?)?.toInt() ?? 600;
              final pieceLen = (rad['piece_length_mm'] as num?)?.toInt();
              final installed = (rad['installed_capacity_W'] as num?)?.toDouble();
              final spec = (pieces != null && pieceLen != null)
                  ? '$rType · $pieces×($height×$pieceLen mm)'
                  : '$rType · ${pieces ?? '-'} parça';
              return [
                (r['room_name'] ?? '-').toString(),
                qh.toStringAsFixed(0),
                spec,
                (rad['total_length_mm'] ?? '-').toString(),
                installed != null ? installed.toStringAsFixed(0) : '-',
              ];
            }).toList(),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 20),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(width: 1.5),
            ),
            child: pw.Text(
              AppConfig.disclaimer,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<void> printOrShare({
    required ProjectSummary project,
    required Map<String, dynamic> calcResult,
  }) async {
    final bytes = await buildProjectPdf(project: project, calcResult: calcResult);
    final safeName = sanitizeReportFileName(project.name);
    await Printing.layoutPdf(
      name: '${safeName}_isi_kaybi_raporu.pdf',
      onLayout: (_) async => bytes,
    );
  }
}
