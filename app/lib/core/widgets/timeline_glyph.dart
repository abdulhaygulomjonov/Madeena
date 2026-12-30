import 'package:flutter/material.dart';

/// Kun jadvali (Timeline) ikonkasi: vertikal o'q, 3 ta tugun va
/// chap–o'ng–chap tomonga chiqqan kapsulalar. Chiziqli, mavzu rangida.
class TimelineGlyph extends StatelessWidget {
  final Color color;
  final double size;
  const TimelineGlyph({super.key, required this.color, this.size = 24});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _TimelinePainter(color),
      );
}

class _TimelinePainter extends CustomPainter {
  final Color color;
  _TimelinePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final fill = Paint()..color = color;

    const x = 12.0; // o'q
    const r = 2.3; // tugun halqasi
    const ys = [5.5, 12.0, 18.5];

    // O'q: tugunlar orasida uzilgan bo'laklar (halqa ichidan chiziq o'tmaydi).
    var from = 1.5;
    for (final y in ys) {
      canvas.drawLine(Offset(x, from), Offset(x, y - r), line);
      from = y + r;
    }
    canvas.drawLine(Offset(x, from), const Offset(x, 22.5), line);

    for (var i = 0; i < ys.length; i++) {
      final y = ys[i];
      final left = i != 1;
      // Tugun: halqa + markaziy nuqta.
      canvas.drawCircle(Offset(x, y), r, line);
      canvas.drawCircle(Offset(x, y), 0.85, fill);
      // Kapsula va unga ulovchi chiziq.
      final pill = left
          ? RRect.fromLTRBR(1.2, y - 1.9, 7.6, y + 1.9, const Radius.circular(1.9))
          : RRect.fromLTRBR(16.4, y - 1.9, 22.8, y + 1.9, const Radius.circular(1.9));
      canvas.drawRRect(pill, line);
      canvas.drawLine(
        Offset(left ? 7.6 : x + r, y),
        Offset(left ? x - r : 16.4, y),
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_TimelinePainter old) => old.color != color;
}
