import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/strings_uz.dart';
import '../../app/theme/app_tokens.dart';

class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  DateTime _day = DateTime.now();

  String _fmtDate(DateTime d) {
    const months = [
      'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun',
      'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'
    ];
    final now = DateTime.now();
    final isToday = d.year == now.year && d.month == now.month && d.day == now.day;
    return '${d.day} ${months[d.month - 1]} ${d.year}${isToday ? ' (bugun)' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final now = DateTime.now();
    final minuteAngle = ((now.hour * 60 + now.minute) / 1440.0) * 2 * math.pi - math.pi / 2;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: t.bd),
            boxShadow: t.cardShadow,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 1))),
                    icon: Icon(Icons.chevron_left_rounded, color: t.mu),
                  ),
                  Expanded(
                    child: Text(
                      _fmtDate(_day),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.tx,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _day = _day.add(const Duration(days: 1))),
                    icon: Icon(Icons.chevron_right_rounded, color: t.mu),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _day = DateTime.now()),
                    child: Text(
                      StringsUz.today,
                      style: TextStyle(color: t.mu, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 240,
                height: 240,
                child: CustomPaint(
                  painter: _ClockRingPainter(
                    ringColor: t.bd.withValues(alpha: 0.7),
                    needleColor: t.tx,
                    labelColor: t.mu,
                    needleAngle: minuteAngle,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Bo’sh vaqt', style: TextStyle(color: t.mu, fontSize: 12.5)),
                        const SizedBox(height: 2),
                        Text(
                          '24 s 0 d',
                          style: TextStyle(
                            color: t.tx,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text('kunning 100%', style: TextStyle(color: t.mu, fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Bu kunda blok yo’q. “Jadval” bo’limidan blok qo’shing.',
                textAlign: TextAlign.center,
                style: TextStyle(color: t.mu, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: t.bg.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: t.bd, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bo’sh vaqt',
                          style: TextStyle(color: t.tx, fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '24 soat · 100.0%',
                          style: TextStyle(color: t.mu, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ClockRingPainter extends CustomPainter {
  final Color ringColor;
  final Color needleColor;
  final Color labelColor;
  final double needleAngle;

  const _ClockRingPainter({
    required this.ringColor,
    required this.needleColor,
    required this.labelColor,
    required this.needleAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width * 0.38;
    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28;
    canvas.drawCircle(center, outerR, ringPaint);

    final needlePaint = Paint()
      ..color = needleColor
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final innerStart = Offset(
      center.dx + math.cos(needleAngle) * (outerR * 0.35),
      center.dy + math.sin(needleAngle) * (outerR * 0.35),
    );
    final outerEnd = Offset(
      center.dx + math.cos(needleAngle) * (outerR + 18),
      center.dy + math.sin(needleAngle) * (outerR + 18),
    );
    canvas.drawLine(innerStart, outerEnd, needlePaint);
    canvas.drawCircle(outerEnd, 4, Paint()..color = needleColor);

    void drawHour(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: TextStyle(color: labelColor, fontSize: 11.5)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    drawHour('00', Offset(center.dx, center.dy - outerR - 26));
    drawHour('06', Offset(center.dx + outerR + 26, center.dy));
    drawHour('12', Offset(center.dx, center.dy + outerR + 26));
    drawHour('18', Offset(center.dx - outerR - 26, center.dy));
  }

  @override
  bool shouldRepaint(covariant _ClockRingPainter oldDelegate) =>
      oldDelegate.needleAngle != needleAngle || oldDelegate.ringColor != ringColor;
}
