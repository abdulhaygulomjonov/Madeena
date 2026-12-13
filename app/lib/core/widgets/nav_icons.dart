import 'package:flutter/material.dart';

enum NavGlyph { home, tasks, garden, stats, profile }

/// Pastki menu uchun maxsus chizilgan ikonkalar: yupqa chiziq + tanlanganda yumshoq "duotone" to'ldirish.
class NavIcon extends StatelessWidget {
  final NavGlyph glyph;
  final bool selected;
  final Color color;
  final double size;
  const NavIcon(this.glyph, {super.key, required this.selected, required this.color, this.size = 26});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _NavPainter(glyph, selected, color, Theme.of(context).brightness == Brightness.dark),
      );
}

class _NavPainter extends CustomPainter {
  final NavGlyph g;
  final bool selected;
  final Color color;
  final bool dark;
  _NavPainter(this.g, this.selected, this.color, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final soft = Paint()..color = color.withValues(alpha: 0.28);

    switch (g) {
      case NavGlyph.home:
        // Uy: tom + ikkinchi (siljigan) tom chizig'i, yarim doira eshik (ichi yumshoq to'ldirilgan).
        final body = Path()
          ..moveTo(5.95, 12.5)
          ..lineTo(5.95, 18.3)
          ..quadraticBezierTo(5.95, 19.87, 7.55, 19.87)
          ..lineTo(17.2, 19.87)
          ..quadraticBezierTo(18.8, 19.87, 18.8, 18.3)
          ..lineTo(18.8, 12.5);
        final door = Path()
          ..moveTo(9.8, 19.87)
          ..lineTo(9.8, 15.2)
          ..quadraticBezierTo(9.8, 13.45, 11.6, 13.45)
          ..lineTo(12.7, 13.45)
          ..quadraticBezierTo(14.52, 13.45, 14.52, 15.2)
          ..lineTo(14.52, 19.87);
        canvas.drawPath(door, soft..style = PaintingStyle.fill);
        canvas.drawPath(body, line);
        canvas.drawPath(door, line);
        canvas.drawPath(
          Path()
            ..moveTo(3.49, 12.86)
            ..lineTo(12.37, 6.86)
            ..lineTo(20.51, 12.86),
          line,
        );
        canvas.drawPath(Path()..moveTo(5.8, 8.31)..lineTo(12.2, 4.02), line);
        canvas.drawPath(Path()..moveTo(13.66, 5.79)..lineTo(18.48, 8.2), line);
      case NavGlyph.tasks:
        // Vazifalar: 3 ta belgi + 3 ta chiziq. Uchinchi belgi qorong'i mavzuda xiralashadi.
        final dim = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color.withValues(alpha: dark ? 0.32 : 1.0);
        for (var i = 0; i < 3; i++) {
          final dy = i * 4.71;
          canvas.drawPath(
            Path()
              ..moveTo(4.99, 7.61 + dy)
              ..lineTo(6.43, 8.79 + dy)
              ..lineTo(9.11, 5.84 + dy),
            i == 2 ? dim : line,
          );
          canvas.drawLine(Offset(11.52, 7.24 + dy), Offset(18.93, 7.24 + dy), line);
        }
      case NavGlyph.garden:
        canvas.drawCircle(const Offset(12, 9.2), 6.3, soft);
        canvas.drawCircle(const Offset(12, 9.2), 6.3, line);
        canvas.drawPath(
          Path()
            ..moveTo(12, 15.5)
            ..lineTo(12, 20.8)
            ..moveTo(12, 18.2)
            ..lineTo(14.7, 16.1)
            ..moveTo(8, 20.8)
            ..lineTo(16, 20.8),
          line,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9, 8.8)
            ..quadraticBezierTo(9.5, 6.9, 11.4, 6.4),
          line..strokeWidth = 1.5,
        );
      case NavGlyph.stats:
        // Statistika: 3 ta to'liq yumaloq ustun, o'sib boruvchi.
        for (final r in const [
          Rect.fromLTRB(4.5, 11.6, 8.5, 19.5),
          Rect.fromLTRB(10, 8.15, 14, 19.5),
          Rect.fromLTRB(15.5, 4.5, 19.5, 19.5),
        ]) {
          final rr = RRect.fromRectAndRadius(r, const Radius.circular(2.0));
          canvas.drawRRect(rr, soft);
          canvas.drawRRect(rr, line);
        }
      case NavGlyph.profile:
        // Profil: boshi va ko'tarilgan qo'li bor odam siluet (yumshoq to'ldirilgan tana).
        final torso = Path()
          ..moveTo(8.4, 20.3)
          ..lineTo(8.4, 16.2)
          ..quadraticBezierTo(8.4, 13.5, 11.1, 13.5)
          ..lineTo(15.7, 13.5)
          ..quadraticBezierTo(18.4, 13.5, 18.4, 16.2)
          ..lineTo(18.4, 20.3)
          ..close();
        canvas.drawPath(torso, soft..style = PaintingStyle.fill);
        canvas.drawPath(torso, line);
        canvas.drawCircle(const Offset(14.2, 7.6), 3.1, soft);
        canvas.drawCircle(const Offset(14.2, 7.6), 3.1, line);
        // Ko'tarilgan qo'l
        canvas.drawPath(
          Path()
            ..moveTo(9.1, 15.0)
            ..lineTo(5.6, 11.4)
            ..lineTo(5.2, 6.4),
          line,
        );
    }
  }

  @override
  bool shouldRepaint(_NavPainter o) => o.g != g || o.selected != selected || o.color != color || o.dark != dark;
}
