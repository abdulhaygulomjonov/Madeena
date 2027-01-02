part of 'fast_grid.dart';

class _GridPainter extends CustomPainter {
  final _FastGridState s;
  final TextDirection dir;
  _GridPainter(this.s, this.dir) : super(repaint: Listenable.merge([s._c, s._imageTick]));

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget;
    final off = s._c.offset;
    final rh = w.rowHeight, lw = w.labelWidth;
    final cols = w.colWidths.length;

    final firstRow = (off.dy / rh).floor();
    final endRow = math.min(w.rowCount, ((off.dy + size.height - rh) / rh).ceil());
    final firstCol = cols == 0 ? 0 : s._colAt(off.dx);
    var endCol = firstCol;
    while (endCol < cols && lw + s._xs[endCol] - off.dx < size.width) {
      endCol++;
    }

    final watch = Stopwatch()..start();
    final cellWatch = Stopwatch();
    final textsBefore = s._newTexts;
    var drawn = 0, images = 0;
    GridCell data(int r, int c) {
      cellWatch.start();
      final cell = w.cell(r, c);
      cellWatch.stop();
      return cell;
    }

    // Chiziqlar har katakka alohida emas, har hududga bitta amal bilan chiziladi.
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = w.lineColor;
    var grid = Path();

    void region(Rect clip, void Function() draw) {
      canvas.save();
      canvas.clipRect(clip);
      grid = Path();
      draw();
      canvas.drawPath(grid, line);
      canvas.restore();
    }

    void cellAt(Rect r, GridCell cell, {bool head = false}) {
      drawn++;
      if (cell.image != null) images++;
      _cell(canvas, r, cell, head: head);
      if (!cell.selected) grid.addRect(r);
    }

    Rect rect(int r, int c) => Rect.fromLTWH(
          c < 0 ? 0 : lw + s._xs[c] - off.dx,
          r < 0 ? 0 : rh + r * rh - off.dy,
          c < 0 ? lw : w.colWidths[c],
          rh,
        );

    s._dense = (endRow - firstRow) * (endCol - firstCol) > 220;
    region(Rect.fromLTRB(lw, rh, size.width, size.height), () {
      for (var r = firstRow; r < endRow; r++) {
        for (var c = firstCol; c < endCol; c++) {
          cellAt(rect(r, c), data(r, c));
        }
      }
    });
    region(Rect.fromLTRB(0, rh, lw, size.height), () {
      for (var r = firstRow; r < endRow; r++) {
        cellAt(rect(r, -1), data(r, -1), head: true);
      }
    });
    region(Rect.fromLTRB(lw, 0, size.width, rh), () {
      for (var c = firstCol; c < endCol; c++) {
        cellAt(rect(-1, c), data(-1, c), head: true);
      }
    });
    region(Rect.fromLTRB(0, 0, lw, rh), () => cellAt(rect(-1, -1), const GridCell(), head: true));
    // Skroll va tinch holat alohida: qaysi biri sekinligi ko'rinsin.
    final mode = s._moving ? 'skroll' : 'tinch';
    Perf.sample('jadval.chizish.$mode', watch.elapsedMicroseconds);
    Perf.sample('jadval.katak-malumoti.$mode', cellWatch.elapsedMicroseconds);
    // "soni" — matni qaytadan o'lchangan chizishlar, qiymatlar — bir chizishdagi jami vaqt.
    if (s._newTexts != textsBefore) Perf.sample('jadval.matn-olchash', s._newTextUs);
    s._newTextUs = 0;
    Perf.note('jadval',
        '${w.rowCount} qator, $cols ustun, ekranda $drawn katak ($images rasm), yozish ${watch.elapsedMilliseconds} ms');

    if (s._maxY > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(size.width - 6, s._thumbTop, 5, s._thumbHeight), const Radius.circular(3)),
        Paint()..color = w.selectColor.withValues(alpha: 0.5),
      );
    }
  }

  void _cell(Canvas canvas, Rect r, GridCell cell, {bool head = false}) {
    final w = s.widget;
    final bg = cell.bg ?? (head ? w.headColor : null);
    if (bg != null) canvas.drawRect(r, Paint()..color = bg);

    final inner = math.max(0.0, r.width - w.padding * 2);
    void draw(TextPainter t) {
      final tall = t.height > r.height;
      if (tall) {
        canvas.save();
        canvas.clipRect(r);
      }
      t.paint(canvas, Offset(r.left + w.padding, r.top + (r.height - t.height) / 2));
      if (tall) canvas.restore();
    }

    final icon = cell.icon;
    final bytes = cell.image, key = cell.imageKey;
    if (icon != null) {
      final color = cell.fg ?? w.textStyle.color;
      draw(s._text(
        String.fromCharCode(icon.codePoint),
        inner,
        color,
        4,
        () => TextStyle(
            fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: w.fontSize * 1.43, color: color),
        cell.align,
        dir,
      ));
    } else if (bytes != null && key != null) {
      final image = s._image(key, bytes);
      if (image != null) paintImage(canvas: canvas, rect: r.deflate(1), image: image, fit: BoxFit.contain);
    } else if (cell.text.isNotEmpty && inner > 1 && s._moving && s._dense && !head) {
      final len = math.min(inner, cell.text.length * w.fontSize * 0.5);
      canvas.drawRect(
        Rect.fromLTWH(r.left + w.padding, r.center.dy - w.fontSize * 0.2, len, w.fontSize * 0.4),
        Paint()..color = (cell.fg ?? w.textStyle.color ?? w.lineColor).withValues(alpha: 0.3),
      );
    } else if (cell.text.isNotEmpty && inner > 1) {
      draw(s._text(
        cell.text,
        inner,
        cell.fg,
        (cell.bold ? 1 : 0) | (cell.italic ? 2 : 0),
        () => w.textStyle.copyWith(
          fontSize: w.fontSize,
          color: cell.fg,
          fontWeight: cell.bold ? FontWeight.w700 : null,
          fontStyle: cell.italic ? FontStyle.italic : null,
        ),
        cell.align,
        dir,
      ));
    }

    if (cell.selected) {
      canvas.drawRect(
        r.deflate(1.25),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = w.selectColor,
      );
    }
  }

  /// Ma'lumot yoki tanlov o'zgarganda ota widget qayta quriladi.
  @override
  bool shouldRepaint(_GridPainter old) => true;
}
