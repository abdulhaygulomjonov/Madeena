// Profil bo'limi uchun umumiy vidjetlar: kartalar, ustunli grafik, maqsad halqasi.
import 'dart:math';
import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';

BoxDecoration profileCardDeco(AppTokens t, {Color? border}) => BoxDecoration(
      color: t.card,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: border ?? t.bd),
      boxShadow: t.cardShadow,
    );

const _monthShort = ['yan', 'fev', 'mar', 'apr', 'may', 'iyn', 'iyl', 'avg', 'sen', 'okt', 'noy', 'dek'];
String fmtShortDate(DateTime d) => '${d.day}-${_monthShort[d.month - 1]}';

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(children: [
        Expanded(
          child: Text(text, style: TextStyle(color: t.tx, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// Bugun / Hafta / Oy kabi 2–3 ta tanlov tugmasi.
class SegmentedTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  const SegmentedTabs({super.key, required this.labels, required this.index, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.bd),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: labels[i],
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == index ? t.ac : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        color: i == index ? t.onAc : t.mu,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ustunli grafik: [values] — har bir ustun, [labels] — ostidagi yozuvlar (bo'sh qator — yozuvsiz).
class XpBarChart extends StatelessWidget {
  final List<int> values;
  final List<String> labels;
  final int highlight; // hozirgi ustun (-1: yo'q)
  final double height;
  const XpBarChart({super.key, required this.values, required this.labels, this.highlight = -1, this.height = 150});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarPainter(values, labels, highlight, t.ac, t.bd, t.mu, t.gold),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<int> values;
  final List<String> labels;
  final int highlight;
  final Color bar, track, text, hi;
  _BarPainter(this.values, this.labels, this.highlight, this.bar, this.track, this.text, this.hi);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const labelH = 18.0;
    final chartH = size.height - labelH;
    final maxV = max(1, values.reduce(max));
    final n = values.length;
    final slot = size.width / n;
    final barW = min(26.0, slot * 0.66);

    canvas.drawLine(Offset(0, chartH), Offset(size.width, chartH), Paint()..color = track..strokeWidth = 1);

    for (var i = 0; i < n; i++) {
      final cx = slot * i + slot / 2;
      final h = values[i] == 0 ? 0.0 : max(4.0, chartH * 0.92 * values[i] / maxV);
      if (h > 0) {
        final rr = RRect.fromRectAndCorners(
          Rect.fromLTWH(cx - barW / 2, chartH - h, barW, h),
          topLeft: Radius.circular(min(8.0, barW / 2)),
          topRight: Radius.circular(min(8.0, barW / 2)),
          bottomLeft: const Radius.circular(2),
          bottomRight: const Radius.circular(2),
        );
        canvas.drawRRect(rr, Paint()..color = i == highlight ? hi : bar.withValues(alpha: 0.72));
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(cx - barW / 2, chartH - 3, barW, 3), const Radius.circular(1.5)),
          Paint()..color = track,
        );
      }
      if (i < labels.length && labels[i].isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(color: i == highlight ? hi : text, fontSize: 10.5, fontWeight: i == highlight ? FontWeight.w800 : FontWeight.w600),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, chartH + 4));
      }
    }

    // Eng baland ustun qiymati.
    final tp = TextPainter(
      text: TextSpan(text: '$maxV', style: TextStyle(color: text, fontSize: 10.5, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(size.width - tp.width, 0));
  }

  @override
  bool shouldRepaint(_BarPainter o) =>
      o.values != values || o.highlight != highlight || o.bar != bar || o.labels != labels;
}

/// Kunlik maqsad halqasi.
class GoalRing extends StatelessWidget {
  final double fraction;
  final double size;
  final Widget? child;
  const GoalRing({super.key, required this.fraction, this.size = 64, this.child});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(fraction.clamp(0.0, 1.0).toDouble(), t.ac, t.bd),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double f;
  final Color fg, bg;
  _RingPainter(this.f, this.fg, this.bg);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 7.0;
    final rect = Rect.fromLTWH(w / 2, w / 2, size.width - w, size.height - w);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..color = bg;
    canvas.drawArc(rect, 0, 2 * pi, false, base);
    if (f > 0) canvas.drawArc(rect, -pi / 2, 2 * pi * f, false, base..color = fg);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.f != f || o.fg != fg || o.bg != bg;
}

/// Daraja rangidagi yumaloq belgi: bosh harf yoki ikonka.
class LevelAvatar extends StatelessWidget {
  final String letter;
  final Color color;
  final double size;
  const LevelAvatar({super.key, required this.letter, required this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.18),
        border: Border.all(color: color, width: 2),
      ),
      child: Text(
        letter,
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: size * 0.42),
      ),
    );
  }
}
