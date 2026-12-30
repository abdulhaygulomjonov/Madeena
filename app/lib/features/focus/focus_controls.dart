// Fokus: taymer boshqaruv tugmalari belgilari.
part of 'focus_screen.dart';

enum _Ctl { stop, play, pause }

/// Taymer tugmalari uchun yumaloq burchakli oddiy belgilar.
class _CtlGlyph extends StatelessWidget {
  final _Ctl kind;
  final Color color;
  final double size;
  const _CtlGlyph(this.kind, {required this.color, required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _CtlPainter(kind, color));
}

class _CtlPainter extends CustomPainter {
  final _Ctl kind;
  final Color color;
  _CtlPainter(this.kind, this.color);

  @override
  void paint(Canvas canvas, Size sz) {
    final w = sz.width, h = sz.height;
    final p = Paint()..color = color..style = PaintingStyle.fill;
    switch (kind) {
      case _Ctl.stop:
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .1, h * .1, w * .8, h * .8), Radius.circular(w * .18)), p);
      case _Ctl.pause:
        final bw = w * .24;
        for (final x in [w * .14, w * .62]) {
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, bw, h), Radius.circular(bw / 2)), p);
        }
      case _Ctl.play:
        final path = Path()
          ..moveTo(w * .22, h * .06)
          ..lineTo(w * .92, h * .5)
          ..lineTo(w * .22, h * .94)
          ..close();
        canvas.drawPath(path, p..strokeJoin = StrokeJoin.round..strokeWidth = w * .1..style = PaintingStyle.fill);
        canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = w * .1..strokeJoin = StrokeJoin.round);
    }
  }

  @override
  bool shouldRepaint(_CtlPainter o) => o.kind != kind || o.color != color;
}
