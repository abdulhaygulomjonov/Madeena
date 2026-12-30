import '../../core/widgets/tappable.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_drawing/path_drawing.dart';
import '../../app/theme/app_tokens.dart';
import 'time_block_consts.dart';
import 'time_block_logic.dart';
import '../../app/l10n/strings_ui.dart';

/// Tanlangan kun (`yyyy-MM-dd`). Asl ilovadagi `V` kabi: Sectograph va
/// Time block bir xil kunni ko'rsatadi.
final tbDayProvider = StateProvider<String>((ref) => todayKey());

const Color _kPillText = Color(0xFFFFF9F0);

final Map<String, Path> _pathCache = {};
Path _iconPath(String key) {
  final k = kTbIcons.containsKey(key) ? key : 'dot';
  return _pathCache.putIfAbsent(k, () => parseSvgPathData(kTbIcons[k]!));
}

/// Stiker: chiziqli ikonka (24x24 yo'l) yoki emoji.
class TbSticker extends StatelessWidget {
  final String icon;
  final Color color;
  final double size;
  const TbSticker({super.key, required this.icon, this.color = _kPillText, this.size = 20});

  @override
  Widget build(BuildContext context) {
    if (isEmojiSticker(icon)) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(icon, style: TextStyle(fontSize: size * .95, height: 1.0, color: color)),
        ),
      );
    }
    return CustomPaint(size: Size.square(size), painter: _IconPainter(_iconPath(icon), color));
  }
}

class _IconPainter extends CustomPainter {
  final Path path;
  final Color color;
  _IconPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _IconPainter old) => old.path != path || old.color != color;
}

/// Rangli faoliyat "tabletkasi" (asl `.apill`).
class ActPill extends StatelessWidget {
  final String name;
  final String icon;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;
  const ActPill({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 14, 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: selected ? t.tx : Colors.transparent, width: 2.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TbSticker(icon: icon, size: 20),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _kPillText, fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return pill;
    return Tappable(minTap: true, behavior: HitTestBehavior.opaque, onTap: onTap, child: pill);
  }
}

/// Punktir chegarali yumaloq to'rtburchak (bo'sh joy kartasi).
class DashedBox extends StatelessWidget {
  final Widget child;
  final Color color;
  final double radius;
  final VoidCallback? onTap;
  const DashedBox({super.key, required this.child, required this.color, this.radius = 18, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tappable(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        painter: _DashPainter(color, radius),
        child: child,
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  final Color color;
  final double radius;
  _DashPainter(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
      Rect.fromLTWH(.5, .5, size.width - 1, size.height - 1),
      Radius.circular(radius),
    );
    final p = Path()..addRRect(rr);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    for (final m in p.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) => old.color != color || old.radius != radius;
}

// ---------------------------------------------------------------------------
// Sectograph: 24 soatlik kun diagrammasi (asl `renderBlocks`)
// ---------------------------------------------------------------------------

class DayChart extends StatelessWidget {
  final Map<String, dynamic> data;
  final String dayKey;
  const DayChart({super.key, required this.data, required this.dayKey});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final segs = daySegs(data, dayKey);
    final cov = List<bool>.filled(1440, false);
    for (final q in segs) {
      for (var i = q.s; i < q.e && i < 1440; i++) {
        cov[i] = true;
      }
    }
    final used = cov.where((x) => x).length;
    final free = 1440 - used;
    final isToday = dayKey == todayKey();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: LayoutBuilder(
            builder: (ctx, cons) {
              final side = math.min(cons.maxWidth, 340.0);
              return SizedBox(
                width: side,
                height: side,
                child: CustomPaint(
                  painter: _ChartPainter(
                    data: data,
                    segs: segs,
                    isToday: isToday,
                    free: free,
                    t: t,
                  ),
                ),
              );
            },
          ),
        ),
        if (segs.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 10),
            child: Text(
              UiStr.sBuKundaBlokYoq,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.mu, fontSize: 13),
            ),
          ),
        const SizedBox(height: 12),
        for (final q in segs) _legendRow(t, q),
        _freeRow(t, free),
      ],
    );
  }

  Widget _legendRow(AppTokens t, DaySeg q) {
    final a = actOf(data, q.b['a']);
    final m = q.e - q.s;
    final title = '${q.b['title'] ?? ''}'.isNotEmpty ? '${q.b['title']}' : '${a['n']}';
    return _row(
      t,
      hexColor(a['c']),
      title,
      '${hm(q.s)} – ${hm(q.e)} · ${durText(m)} · ${(m / 14.4).toStringAsFixed(m % 144 != 0 ? 1 : 0)}%',
    );
  }

  Widget _freeRow(AppTokens t, int free) =>
      _row(t, t.bd, 'Bo’sh vaqt', '${durText(free)} · ${(free / 14.4).toStringAsFixed(1)}%');

  Widget _row(AppTokens t, Color dot, String title, String sub) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: t.bg.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w700)),
                  Text(sub, style: TextStyle(color: t.mu, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ChartPainter extends CustomPainter {
  final Map<String, dynamic> data;
  final List<DaySeg> segs;
  final bool isToday;
  final int free;
  final AppTokens t;

  _ChartPainter({
    required this.data,
    required this.segs,
    required this.isToday,
    required this.free,
    required this.t,
  });

  static const double R = 42, r = 25;
  static const Offset c = Offset(50, 50);

  Offset _pt(double rad, double deg) {
    final a = deg * math.pi / 180;
    return Offset(50 + rad * math.sin(a), 50 - rad * math.cos(a));
  }

  Path _sector(double a0, double a1) {
    if (a1 - a0 > 359.9) a1 = a0 + 359.9;
    final start = (a0 - 90) * math.pi / 180;
    final sweep = (a1 - a0) * math.pi / 180;
    final p = Path();
    p.arcTo(Rect.fromCircle(center: c, radius: R), start, sweep, true);
    p.arcTo(Rect.fromCircle(center: c, radius: r), start + sweep, -sweep, false);
    p.close();
    return p;
  }

  void _text(Canvas canvas, String s, Offset center, double size, Color color, {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(color: color, fontSize: size, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 104);
    canvas.translate(2, 2);

    // Asos halqa
    canvas.drawCircle(
      c,
      (R + r) / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = R - r
        ..color = t.bg,
    );

    // Sektorlar
    for (final q in segs) {
      final a = actOf(data, q.b['a']);
      final path = _sector(q.s / 4, q.e / 4);
      canvas.drawPath(path, Paint()..color = hexColor(a['c']));
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .7
          ..color = t.card,
      );
    }

    // Sektor ichidagi stikerlar (75 daqiqadan uzun bloklarda)
    for (final q in segs) {
      if (q.e - q.s < 75) continue;
      final a = actOf(data, q.b['a']);
      final icon = '${a['i'] ?? 'dot'}';
      final mid = _pt((R + r) / 2, (q.s + q.e) / 8);
      canvas.save();
      canvas.translate(mid.dx - 5.5, mid.dy - 5.5);
      canvas.scale(.46);
      if (isEmojiSticker(icon)) {
        _text(canvas, icon, const Offset(12, 12), 19, _kPillText);
      } else {
        canvas.drawPath(
          _iconPath(icon),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = _kPillText,
        );
      }
      canvas.restore();
    }

    // Hozirgi vaqt ko'rsatkichi
    if (isToday) {
      final n = DateTime.now();
      final an = (n.hour * 60 + n.minute) / 4;
      final p0 = _pt(r - 3, an), p1 = _pt(R + 3, an);
      canvas.drawLine(
        p0,
        p1,
        Paint()
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round
          ..color = t.tx,
      );
      canvas.drawCircle(p1, 1.6, Paint()..color = t.tx);
    }

    // Soat yozuvlari
    _text(canvas, '00', const Offset(50, 2.5), 4, t.mu);
    _text(canvas, '06', const Offset(97.5, 50), 4, t.mu);
    _text(canvas, '12', const Offset(50, 97.5), 4, t.mu);
    _text(canvas, '18', const Offset(2.5, 50), 4, t.mu);

    // Markaz: bo'sh vaqt
    _text(canvas, 'Bo’sh vaqt', const Offset(50, 45.5), 4.6, t.mu);
    _text(canvas, '${free ~/ 60} s ${free % 60} d', const Offset(50, 53), 7.2, t.tx, bold: true);
    _text(canvas, 'kunning ${(free / 14.4).round()}%', const Offset(50, 59), 4, t.mu);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) => true;
}
