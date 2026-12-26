import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Decorative building section, with no example project or invented readings.
class HeatSection extends StatelessWidget {
  const HeatSection({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: CustomPaint(
        size: const Size(240, 144),
        painter: _SectionPainter(context.tokens),
      ),
    ),
  );
}

class _SectionPainter extends CustomPainter {
  const _SectionPainter(this.colors);
  final AppTokens colors;

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()..color = colors.borderStrong;
    for (var y = 12.0; y <= 132; y += 12) {
      for (var x = 12.0; x <= 228; x += 12) {
        canvas.drawCircle(Offset(x, y), .8, guide);
      }
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colors.textSecondary;
    final house = Path()
      ..moveTo(60, 120)
      ..lineTo(60, 64)
      ..lineTo(120, 28)
      ..lineTo(180, 64)
      ..lineTo(180, 120)
      ..close();
    canvas.drawPath(house, Paint()..color = colors.surface2);
    canvas.drawPath(house, stroke);
    canvas.drawPath(
      Path()
        ..moveTo(48, 64)
        ..lineTo(120, 20)
        ..lineTo(192, 64)
        ..moveTo(60, 72)
        ..lineTo(180, 72)
        ..moveTo(120, 72)
        ..lineTo(120, 120)
        ..moveTo(36, 120)
        ..lineTo(204, 120),
      stroke,
    );
    for (final x in [78.0, 138.0]) {
      final window = Rect.fromLTWH(x, 84, 24, 24);
      canvas.drawRect(window, Paint()..color = colors.accentSoft);
      canvas.drawRect(window, stroke);
      canvas.drawLine(Offset(x + 12, 84), Offset(x + 12, 108), stroke);
    }
    for (var x = 48.0; x <= 192; x += 8) {
      canvas.drawLine(Offset(x, 124), Offset(x - 6, 130), guide);
    }
    stroke.color = colors.accentText;
    void heat(double x, double y, double angle) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..cubicTo(4, -8, 14, -8, 14, -19)
          ..lineTo(14, -29)
          ..moveTo(8, -23)
          ..lineTo(14, -29)
          ..lineTo(20, -23),
        stroke,
      );
      canvas.restore();
    }

    heat(72, 46, -.6);
    heat(146, 58, .6);
    heat(53, 84, -1.57);
    heat(187, 98, 1.57);
  }

  @override
  bool shouldRepaint(_SectionPainter oldDelegate) =>
      colors != oldDelegate.colors;
}
