import 'dart:async';
import '../../core/utils/perf.dart';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Bitta katakning ko'rinishi.
class GridCell {
  final String text;
  final IconData? icon;
  final String? imageKey;
  final Uint8List? image;
  final Color? bg, fg;
  final bool bold, italic, selected;
  final TextAlign align;
  const GridCell({
    this.text = '',
    this.icon,
    this.imageKey,
    this.image,
    this.bg,
    this.fg,
    this.bold = false,
    this.italic = false,
    this.selected = false,
    this.align = TextAlign.center,
  });
}

/// Surilish holati: o'zgarganda faqat qayta chiziladi, widgetlar qayta qurilmaydi.
class FastGridController extends ChangeNotifier {
  Offset _offset = Offset.zero;
  Offset? _max;
  Offset get offset => _offset;

  Offset _clamp(Offset o) {
    final m = _max;
    if (m == null) return o;
    return Offset(o.dx.clamp(0.0, m.dx).toDouble(), o.dy.clamp(0.0, m.dy).toDouble());
  }

  void jumpTo(Offset o) {
    final next = _clamp(o);
    if (next == _offset) return;
    _offset = next;
    notifyListeners();
  }

  void _layout(Offset max) {
    _max = max;
    _offset = _clamp(_offset);
  }
}

/// Canvas'da chiziladigan jadval: faqat ekranda ko'ringan kataklar hisoblanadi.
/// Qator -1 — sarlavha, ustun -1 — qator raqami.
class FastGrid extends StatefulWidget {
  final FastGridController controller;
  final int rowCount;
  final List<double> colWidths;
  final double rowHeight, labelWidth, fontSize, padding;
  final TextStyle textStyle;
  final Color headColor, lineColor, selectColor;
  final GridCell Function(int row, int col) cell;
  final void Function(int row, int col) onTap;

  /// true qaytarsa, barmoqni surish tanlovni kengaytiradi.
  final bool Function(int row, int col) onLongPress;
  final void Function(int row, int col) onSelectDrag;

  const FastGrid({
    required this.controller,
    required this.rowCount,
    required this.colWidths,
    required this.rowHeight,
    required this.labelWidth,
    required this.fontSize,
    required this.padding,
    required this.textStyle,
    required this.headColor,
    required this.lineColor,
    required this.selectColor,
    required this.cell,
    required this.onTap,
    required this.onLongPress,
    required this.onSelectDrag,
    super.key,
  });

  @override
  State<FastGrid> createState() => _FastGridState();
}

class _FastGridState extends State<FastGrid> with TickerProviderStateMixin {
  late final AnimationController _fx, _fy;
  // Kalitda TextStyle yo'q: har katak uchun uslub yasash va xeshlash qimmat.
  final _texts = <(String, double, Color?, int, TextAlign), TextPainter>{};
  final _images = <String, ui.Image?>{};
  final _imageTick = ValueNotifier<int>(0);
  List<double> _xs = const [0];
  Size _size = Size.zero;
  bool _stoppedFling = false, _selecting = false;

  /// Zich jadval aylantirilayotganda matn o'rniga chiziqcha chiziladi,
  /// to'xtashi bilan matn qaytadi.
  bool _moving = false, _dense = false;
  Timer? _settle;

  void _onScroll() {
    _moving = true;
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 120), () {
      _moving = false;
      _imageTick.value++;
    });
  }

  /// Skroll tutqichi ushlangan joy (tutqich tepasidan).
  double? _grab;

  FastGridController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _fx = AnimationController.unbounded(vsync: this);
    _fy = AnimationController.unbounded(vsync: this);
    _c.addListener(_onScroll);
    _fx.addListener(() => _c.jumpTo(Offset(_fx.value, _c.offset.dy)));
    _fy.addListener(() => _c.jumpTo(Offset(_c.offset.dx, _fy.value)));
  }

  @override
  void dispose() {
    _c.removeListener(_onScroll);
    _settle?.cancel();
    _fx.dispose();
    _fy.dispose();
    _clearTexts();
    for (final i in _images.values) {
      i?.dispose();
    }
    _imageTick.dispose();
    super.dispose();
  }

  void _clearTexts() {
    for (final t in _texts.values) {
      t.dispose();
    }
    _texts.clear();
  }

  double get _trackHeight => math.max(1.0, _size.height - widget.rowHeight);
  double get _contentHeight => widget.rowCount * widget.rowHeight;
  double get _maxY => math.max(0.0, _contentHeight - _trackHeight);
  double get _thumbHeight =>
      math.min(_trackHeight, math.max(48.0, _trackHeight * _trackHeight / math.max(1.0, _contentHeight)));
  double get _thumbTop =>
      widget.rowHeight + (_maxY == 0 ? 0.0 : _c.offset.dy / _maxY * (_trackHeight - _thumbHeight));

  /// x o'qidagi (mazmun koordinatasi) ustun.
  int _colAt(double x) {
    var lo = 0, hi = widget.colWidths.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (_xs[mid] <= x) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  (int, int)? _hit(Offset p) {
    var row = -1, col = -1;
    if (p.dy >= widget.rowHeight) {
      row = ((p.dy - widget.rowHeight + _c.offset.dy) / widget.rowHeight).floor();
      if (row >= widget.rowCount) return null;
    }
    if (p.dx >= widget.labelWidth) {
      final x = p.dx - widget.labelWidth + _c.offset.dx;
      if (x >= _xs.last) return null;
      col = _colAt(x);
    }
    return (row, col);
  }

  void _panStart(DragStartDetails d) {
    final p = d.localPosition;
    final top = _thumbTop;
    _grab = _maxY > 0 && p.dx >= _size.width - 28 && p.dy >= top && p.dy <= top + _thumbHeight ? p.dy - top : null;
  }

  void _panUpdate(DragUpdateDetails d) {
    final g = _grab;
    if (g == null) {
      _c.jumpTo(_c.offset - d.delta);
      return;
    }
    final free = _trackHeight - _thumbHeight;
    if (free <= 0) return;
    _c.jumpTo(Offset(_c.offset.dx, (d.localPosition.dy - g - widget.rowHeight) / free * _maxY));
  }

  void _panEnd(DragEndDetails d) {
    if (_grab != null) {
      _grab = null;
      return;
    }
    final v = d.velocity.pixelsPerSecond;
    if (v.dx.abs() > 50) {
      _fx.value = _c.offset.dx;
      _fx.animateWith(ClampingScrollSimulation(position: _c.offset.dx, velocity: -v.dx));
    }
    if (v.dy.abs() > 50) {
      _fy.value = _c.offset.dy;
      _fy.animateWith(ClampingScrollSimulation(position: _c.offset.dy, velocity: -v.dy));
    }
  }

  void _dragSelect(Offset p) {
    if (!_selecting) return;
    var dx = 0.0, dy = 0.0;
    if (p.dx > _size.width - 32) dx = 24;
    if (p.dx < widget.labelWidth + 24) dx = -24;
    if (p.dy > _size.height - 32) dy = widget.rowHeight / 2;
    if (p.dy < widget.rowHeight + 24) dy = -widget.rowHeight / 2;
    if (dx != 0 || dy != 0) _c.jumpTo(_c.offset + Offset(dx, dy));
    final h = _hit(p);
    if (h != null && h.$1 >= 0 && h.$2 >= 0) widget.onSelectDrag(h.$1, h.$2);
  }

  /// Tezlik hisoboti uchun: keshda bo'lmagan matnlar soni va o'lchash vaqti.
  int _newTexts = 0, _newTextUs = 0;

  /// [kind]: 1 — qalin, 2 — kursiv, 4 — ikonka.
  TextPainter _text(
      String s, double width, Color? color, int kind, TextStyle Function() style, TextAlign align, TextDirection dir) {
    final key = (s, width, color, kind, align);
    final old = _texts[key];
    if (old != null) return old;
    // Hammasini birdan o'chirish skrollda sakrash beradi: faqat eng eskilari chiqariladi.
    if (_texts.length >= 4000) {
      for (final k in _texts.keys.take(500).toList()) {
        _texts.remove(k)?.dispose();
      }
    }
    final watch = Stopwatch()..start();
    final painter = TextPainter(
      text: TextSpan(text: s, style: style()),
      textAlign: align,
      textDirection: dir,
      maxLines: 2,
      ellipsis: '…',
    )..layout(minWidth: width, maxWidth: width);
    _newTexts++;
    _newTextUs += watch.elapsedMicroseconds;
    return _texts[key] = painter;
  }

  @override
  void didUpdateWidget(FastGrid old) {
    super.didUpdateWidget(old);
    if (old.textStyle != widget.textStyle || old.fontSize != widget.fontSize) _clearTexts();
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onScroll);
      widget.controller.addListener(_onScroll);
    }
  }

  ui.Image? _image(String key, Uint8List bytes) {
    if (_images.containsKey(key)) return _images[key];
    _images[key] = null;
    () async {
      try {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        codec.dispose();
        if (!mounted) {
          frame.image.dispose();
          return;
        }
        _images[key] = frame.image;
        _imageTick.value++;
      } catch (_) {
        // Buzuq rasm: katak bo'sh qoladi.
        debugPrint('Jadval rasmi ochilmadi');
      }
    }();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final xs = List<double>.filled(widget.colWidths.length + 1, 0);
    for (var i = 0; i < widget.colWidths.length; i++) {
      xs[i + 1] = xs[i] + widget.colWidths[i];
    }
    _xs = xs;
    final dir = Directionality.of(context);
    return LayoutBuilder(builder: (context, box) {
      _size = box.biggest;
      _c._layout(Offset(math.max(0.0, xs.last + widget.labelWidth - _size.width), _maxY));
      return Listener(
        onPointerDown: (_) {
          _stoppedFling = _fx.isAnimating || _fy.isAnimating;
          _fx.stop();
          _fy.stop();
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          dragStartBehavior: DragStartBehavior.down,
          onTapUp: (d) {
            if (_stoppedFling) return;
            final h = _hit(d.localPosition);
            if (h != null) widget.onTap(h.$1, h.$2);
          },
          onPanStart: _panStart,
          onPanUpdate: _panUpdate,
          onPanEnd: _panEnd,
          onLongPressStart: (d) {
            final h = _hit(d.localPosition);
            if (h == null || !widget.onLongPress(h.$1, h.$2)) return;
            HapticFeedback.mediumImpact();
            _selecting = true;
          },
          onLongPressMoveUpdate: (d) => _dragSelect(d.localPosition),
          onLongPressEnd: (_) => _selecting = false,
          onLongPressCancel: () => _selecting = false,
          child: RepaintBoundary(
            child: CustomPaint(size: _size, painter: _GridPainter(this, dir)),
          ),
        ),
      );
    });
  }
}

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
