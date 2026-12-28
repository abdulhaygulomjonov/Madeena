import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';

/// Madeena ilovasi uchun zamonaviy duotone vektor ikonkalar:
/// Yashil Gumbaz zumrad chiziqlari + yumshoq fon + oltin mikro-aksentlar.
enum MadeenaGlyph {
  // Menyu (BO'LIMLAR)
  daloil,
  tables,
  today,
  apps,
  // Menyu (VOSITALAR)
  notifications,
  zikr,
  dates,
  calculator,
  notes,
  settings,
  // Sozlamalar (Afzalliklar)
  theme,
  pinLock,
  assistButton,
  assistService,
  zikrMode,
  city,
  backup,
  restore,
}

class MadeenaIcon extends StatelessWidget {
  final MadeenaGlyph glyph;
  final double size;
  final Color? primary;
  final Color? accent;

  const MadeenaIcon(
    this.glyph, {
    super.key,
    this.size = 21,
    this.primary,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = primary ?? t.ac;
    final a = accent ?? t.gold;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MadeenaIconPainter(glyph: glyph, primary: p, accent: a),
      ),
    );
  }
}

class _MadeenaIconPainter extends CustomPainter {
  final MadeenaGlyph glyph;
  final Color primary;
  final Color accent;

  const _MadeenaIconPainter({
    required this.glyph,
    required this.primary,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    final stroke = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final thin = Paint()
      ..color = primary.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final soft = Paint()
      ..color = primary.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    final solid = Paint()
      ..color = primary
      ..style = PaintingStyle.fill;

    final goldFill = Paint()
      ..color = accent
      ..style = PaintingStyle.fill;

    final goldStroke = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final goldSoft = Paint()
      ..color = accent.withValues(alpha: 0.24)
      ..style = PaintingStyle.fill;

    switch (glyph) {
      case MadeenaGlyph.daloil:
        // Ochiq duolar kitobi + oltin xatcho'p + yulduzcha
        final leftPage = Path()
          ..moveTo(12, 8.2)
          ..quadraticBezierTo(8.5, 6.2, 4.2, 7.6)
          ..lineTo(4.2, 17.5)
          ..quadraticBezierTo(8.5, 16.0, 12, 18.2)
          ..close();
        final rightPage = Path()
          ..moveTo(12, 8.2)
          ..quadraticBezierTo(15.5, 6.2, 19.8, 7.6)
          ..lineTo(19.8, 17.5)
          ..quadraticBezierTo(15.5, 16.0, 12, 18.2)
          ..close();
        canvas.drawPath(leftPage, soft);
        canvas.drawPath(rightPage, soft);
        canvas.drawPath(leftPage, stroke);
        canvas.drawPath(rightPage, stroke);
        // Tashqi muqova qirrasi
        canvas.drawPath(
          Path()
            ..moveTo(2.8, 9.2)
            ..lineTo(2.8, 18.8)
            ..quadraticBezierTo(7.8, 17.4, 12, 19.7)
            ..quadraticBezierTo(16.2, 17.4, 21.2, 18.8)
            ..lineTo(21.2, 9.2),
          thin,
        );
        // Oltin xatcho'p
        final ribbon = Path()
          ..moveTo(15.2, 16.8)
          ..lineTo(15.2, 21.4)
          ..lineTo(16.3, 20.5)
          ..lineTo(17.4, 21.4)
          ..lineTo(17.4, 17.2)
          ..close();
        canvas.drawPath(ribbon, goldFill);
        // Yulduzcha
        _drawSparkle(canvas, const Offset(12, 3.6), 1.9, goldFill);

      case MadeenaGlyph.tables:
        // Yuqori sarlavha qatori ajratilgan zamonaviy jadval
        final frame = RRect.fromRectAndRadius(const Rect.fromLTWH(3.4, 4.4, 17.2, 15.2), const Radius.circular(3.2));
        final header = Path()
          ..addRRect(RRect.fromRectAndCorners(
            const Rect.fromLTWH(3.4, 4.4, 17.2, 4.4),
            topLeft: const Radius.circular(3.2),
            topRight: const Radius.circular(3.2),
          ));
        canvas.drawPath(header, Paint()..color = primary.withValues(alpha: 0.28));
        canvas.drawRRect(frame, stroke);
        canvas.drawLine(const Offset(3.4, 8.8), const Offset(20.6, 8.8), stroke);
        canvas.drawLine(const Offset(3.4, 12.6), const Offset(20.6, 12.6), thin);
        canvas.drawLine(const Offset(3.4, 16.1), const Offset(20.6, 16.1), thin);
        canvas.drawLine(const Offset(9.2, 8.8), const Offset(9.2, 19.6), thin);
        canvas.drawLine(const Offset(14.8, 8.8), const Offset(14.8, 19.6), thin);

      case MadeenaGlyph.today:
        // Bugungi kun oltin nuqta/halqa bilan belgilangan taqvim
        final box = RRect.fromRectAndRadius(const Rect.fromLTWH(3.5, 5.2, 17.0, 15.3), const Radius.circular(3.4));
        canvas.drawRRect(box, soft);
        canvas.drawPath(
          Path()
            ..addRRect(RRect.fromRectAndCorners(
              const Rect.fromLTWH(3.5, 5.2, 17.0, 4.4),
              topLeft: const Radius.circular(3.4),
              topRight: const Radius.circular(3.4),
            )),
          Paint()..color = primary.withValues(alpha: 0.26),
        );
        canvas.drawRRect(box, stroke);
        canvas.drawLine(const Offset(3.5, 9.6), const Offset(20.5, 9.6), stroke);
        canvas.drawLine(const Offset(8.0, 3.3), const Offset(8.0, 6.4), stroke);
        canvas.drawLine(const Offset(16.0, 3.3), const Offset(16.0, 6.4), stroke);
        // Mayda katakchalar
        for (final cx in [7.7, 12.0, 16.3]) {
          for (final cy in [12.9, 16.6]) {
            if (cx == 12.0 && cy == 16.6) continue;
            canvas.drawCircle(Offset(cx, cy), 1.05, Paint()..color = primary.withValues(alpha: 0.45));
          }
        }
        // Bugungi kun (oltin halqa + nuqta)
        canvas.drawCircle(const Offset(12.0, 16.6), 2.4, goldSoft);
        canvas.drawCircle(const Offset(12.0, 16.6), 2.4, goldStroke..strokeWidth = 1.25);
        canvas.drawCircle(const Offset(12.0, 16.6), 1.0, goldFill);

      case MadeenaGlyph.apps:
        // 2×2 bento plitkalar (o'ng yuqorisi qiyshaygan oltin rangda)
        for (final rect in [
          const Rect.fromLTWH(4.0, 4.4, 6.6, 6.6),
          const Rect.fromLTWH(4.0, 13.2, 6.6, 6.6),
          const Rect.fromLTWH(13.0, 13.2, 6.6, 6.6),
        ]) {
          final rr = RRect.fromRectAndRadius(rect, const Radius.circular(2.1));
          canvas.drawRRect(rr, soft);
          canvas.drawRRect(rr, stroke);
        }
        canvas.save();
        canvas.translate(16.6, 7.6);
        canvas.rotate(0.45);
        final goldTile = RRect.fromRectAndRadius(const Rect.fromLTWH(-3.1, -3.1, 6.2, 6.2), const Radius.circular(1.9));
        canvas.drawRRect(goldTile, goldSoft);
        canvas.drawRRect(goldTile, goldStroke);
        canvas.restore();

      case MadeenaGlyph.notifications:
        // Oltin nuqtali silliq qo'ng'iroqcha
        final bell = Path()
          ..moveTo(12, 4.0)
          ..cubicTo(8.2, 4.0, 6.6, 7.0, 6.6, 10.6)
          ..lineTo(6.6, 14.0)
          ..lineTo(4.7, 16.6)
          ..quadraticBezierTo(4.5, 17.3, 5.2, 17.3)
          ..lineTo(18.8, 17.3)
          ..quadraticBezierTo(19.5, 17.3, 19.3, 16.6)
          ..lineTo(17.4, 14.0)
          ..lineTo(17.4, 10.6)
          ..cubicTo(17.4, 7.0, 15.8, 4.0, 12, 4.0)
          ..close();
        canvas.drawPath(bell, soft);
        canvas.drawPath(bell, stroke);
        canvas.drawArc(const Rect.fromLTWH(9.7, 16.2, 4.6, 3.6), 0.1, math.pi - 0.2, false, stroke);
        canvas.drawLine(const Offset(12, 2.7), const Offset(12, 4.0), stroke);
        canvas.drawCircle(const Offset(17.4, 6.4), 2.5, goldFill);

      case MadeenaGlyph.zikr:
        // Egri tasbeh marjoni + popuk + oltin uchqun
        final beads = <Offset>[
          const Offset(8.2, 13.8),
          const Offset(7.4, 11.1),
          const Offset(8.2, 8.2),
          const Offset(10.2, 5.9),
          const Offset(13.0, 4.8),
          const Offset(15.9, 5.4),
          const Offset(17.7, 7.6),
          const Offset(17.5, 10.6),
          const Offset(15.8, 13.2),
          const Offset(13.2, 14.9),
          const Offset(10.5, 15.2),
        ];
        for (final b in beads) {
          canvas.drawCircle(b, 1.35, Paint()..color = primary.withValues(alpha: 0.22));
          canvas.drawCircle(b, 1.35, stroke..strokeWidth = 1.25);
        }
        // Imom donasi va popuk
        canvas.drawLine(const Offset(8.6, 15.2), const Offset(6.5, 18.0), stroke..strokeWidth = 1.4);
        final tassel = Path()
          ..moveTo(6.4, 18.0)
          ..lineTo(4.6, 20.6)
          ..lineTo(7.1, 21.1)
          ..close();
        canvas.drawPath(tassel, soft);
        canvas.drawPath(tassel, stroke..strokeWidth = 1.2);
        _drawSparkle(canvas, const Offset(19.6, 16.0), 1.45, goldFill);
        _drawSparkle(canvas, const Offset(5.4, 6.0), 1.15, goldFill);

      case MadeenaGlyph.dates:
        // Yarim oy va oltin yulduzli hijriy taqvim
        final box = RRect.fromRectAndRadius(const Rect.fromLTWH(3.5, 5.2, 17.0, 15.3), const Radius.circular(3.4));
        canvas.drawRRect(box, soft);
        canvas.drawPath(
          Path()
            ..addRRect(RRect.fromRectAndCorners(
              const Rect.fromLTWH(3.5, 5.2, 17.0, 4.4),
              topLeft: const Radius.circular(3.4),
              topRight: const Radius.circular(3.4),
            )),
          Paint()..color = primary.withValues(alpha: 0.26),
        );
        canvas.drawRRect(box, stroke);
        canvas.drawLine(const Offset(3.5, 9.6), const Offset(20.5, 9.6), stroke);
        canvas.drawLine(const Offset(8.0, 3.3), const Offset(8.0, 6.4), stroke);
        canvas.drawLine(const Offset(16.0, 3.3), const Offset(16.0, 6.4), stroke);
        _drawCrescent(canvas, const Offset(11.3, 15.1), 3.1, primary);
        _drawSparkle(canvas, const Offset(14.5, 13.7), 1.35, goldFill);

      case MadeenaGlyph.calculator:
        // Zamonaviy yumshatilgan kalkulyator (+, -, x, =)
        final body = RRect.fromRectAndRadius(const Rect.fromLTWH(4.6, 3.2, 14.8, 17.6), const Radius.circular(3.4));
        canvas.drawRRect(body, soft);
        canvas.drawRRect(body, stroke);
        final screen = RRect.fromRectAndRadius(const Rect.fromLTWH(7.1, 5.8, 9.8, 3.2), const Radius.circular(1.0));
        canvas.drawRRect(screen, Paint()..color = primary.withValues(alpha: 0.25));
        canvas.drawRRect(screen, thin);
        // +
        canvas.drawLine(const Offset(7.9, 12.6), const Offset(10.5, 12.6), stroke..strokeWidth = 1.45);
        canvas.drawLine(const Offset(9.2, 11.3), const Offset(9.2, 13.9), stroke..strokeWidth = 1.45);
        // -
        canvas.drawLine(const Offset(13.5, 12.6), const Offset(16.1, 12.6), stroke..strokeWidth = 1.45);
        // x
        canvas.drawLine(const Offset(8.1, 16.0), const Offset(10.3, 18.2), stroke..strokeWidth = 1.45);
        canvas.drawLine(const Offset(10.3, 16.0), const Offset(8.1, 18.2), stroke..strokeWidth = 1.45);
        // = (oltin aksent)
        canvas.drawLine(const Offset(13.5, 16.3), const Offset(16.1, 16.3), goldStroke..strokeWidth = 1.55);
        canvas.drawLine(const Offset(13.5, 18.0), const Offset(16.1, 18.0), goldStroke..strokeWidth = 1.55);

      case MadeenaGlyph.notes:
        // Ustma-ust varaqlar + burchak ostidagi qalam
        final back = RRect.fromRectAndRadius(const Rect.fromLTWH(4.0, 5.6, 12.2, 14.8), const Radius.circular(2.6));
        canvas.drawRRect(back, thin);
        final front = RRect.fromRectAndRadius(const Rect.fromLTWH(5.6, 4.0, 12.2, 14.8), const Radius.circular(2.6));
        canvas.drawRRect(front, soft);
        canvas.drawRRect(front, stroke);
        canvas.drawLine(const Offset(8.4, 8.1), const Offset(14.0, 8.1), thin);
        canvas.drawLine(const Offset(8.4, 11.2), const Offset(13.2, 11.2), thin);
        canvas.drawLine(const Offset(8.4, 14.3), const Offset(11.6, 14.3), thin);
        // Qalam
        final pen = Path()
          ..moveTo(13.0, 15.6)
          ..lineTo(18.6, 9.8)
          ..lineTo(20.6, 11.7)
          ..lineTo(14.9, 17.5)
          ..lineTo(12.2, 18.3)
          ..close();
        canvas.drawPath(pen, Paint()..color = accent.withValues(alpha: 0.28));
        canvas.drawPath(pen, stroke..strokeWidth = 1.4);

      case MadeenaGlyph.settings:
        // Ichki oltin halqali yumshatilgan tishli g'ildirak
        final gear = Path();
        const teeth = 8;
        const cx = 12.0, cy = 12.0;
        const rOuter = 9.0, rInner = 6.9;
        for (var i = 0; i < teeth * 4; i++) {
          final a = (i * math.pi * 2) / (teeth * 4);
          final mod = i % 4;
          final r = (mod == 0 || mod == 1) ? rOuter : rInner;
          final x = cx + math.cos(a - 0.1) * r;
          final y = cy + math.sin(a - 0.1) * r;
          if (i == 0) {
            gear.moveTo(x, y);
          } else {
            gear.lineTo(x, y);
          }
        }
        gear.close();
        canvas.drawPath(gear, soft);
        canvas.drawPath(gear, stroke);
        canvas.drawCircle(const Offset(cx, cy), 4.0, goldStroke..strokeWidth = 1.55);
        canvas.drawCircle(const Offset(cx, cy), 2.1, soft);
        canvas.drawCircle(const Offset(cx, cy), 2.1, stroke..strokeWidth = 1.35);

      case MadeenaGlyph.theme:
        // Oltin quyosh + zumrad yarim oy
        canvas.drawCircle(const Offset(14.6, 9.6), 3.7, goldSoft);
        canvas.drawCircle(const Offset(14.6, 9.6), 2.9, goldFill);
        for (var i = 0; i < 6; i++) {
          final ang = -1.2 + i * 0.56;
          canvas.drawLine(
            Offset(14.6 + math.cos(ang) * 4.9, 9.6 + math.sin(ang) * 4.9),
            Offset(14.6 + math.cos(ang) * 6.2, 9.6 + math.sin(ang) * 6.2),
            goldStroke..strokeWidth = 1.35,
          );
        }
        _drawCrescent(canvas, const Offset(10.6, 13.6), 6.2, primary, fillAlpha: 0.22);

      case MadeenaGlyph.pinLock:
        // Yumshatilgan qulf + oltin kalit teshigi
        final body = RRect.fromRectAndRadius(const Rect.fromLTWH(5.2, 10.6, 13.6, 10.0), const Radius.circular(3.0));
        canvas.drawRRect(body, soft);
        canvas.drawRRect(body, stroke);
        final shackle = Path()
          ..moveTo(8.1, 10.6)
          ..lineTo(8.1, 7.6)
          ..arcToPoint(const Offset(15.9, 7.6), radius: const Radius.circular(3.9))
          ..lineTo(15.9, 10.6);
        canvas.drawPath(shackle, stroke);
        canvas.drawCircle(const Offset(12, 14.6), 1.45, goldFill);
        canvas.drawLine(const Offset(12, 15.6), const Offset(12, 17.6), goldStroke..strokeWidth = 1.9);

      case MadeenaGlyph.assistButton:
        // Suzuvchi yordamchi tugma + oltin ichki halqa + nuqtalar
        canvas.drawCircle(const Offset(12, 12), 7.2, soft);
        canvas.drawCircle(const Offset(12, 12), 7.2, stroke);
        canvas.drawCircle(const Offset(12, 12), 3.6, goldStroke..strokeWidth = 1.7);
        canvas.drawCircle(const Offset(19.6, 5.6), 1.15, Paint()..color = primary.withValues(alpha: 0.65));
        canvas.drawCircle(const Offset(4.8, 18.8), 1.0, Paint()..color = accent);
        canvas.drawCircle(const Offset(20.2, 10.4), 0.75, goldFill);

      case MadeenaGlyph.assistService:
        // Doira ichidagi silliq maxsus imkoniyatlar belgisi
        canvas.drawCircle(const Offset(12, 12), 8.6, soft);
        canvas.drawCircle(const Offset(12, 12), 8.6, stroke);
        canvas.drawCircle(const Offset(12, 7.6), 1.5, solid);
        canvas.drawLine(const Offset(7.4, 10.8), const Offset(16.6, 10.8), stroke..strokeWidth = 1.6);
        canvas.drawLine(const Offset(12, 10.8), const Offset(12, 14.2), stroke..strokeWidth = 1.65);
        canvas.drawLine(const Offset(12, 14.2), const Offset(9.5, 17.9), stroke..strokeWidth = 1.6);
        canvas.drawLine(const Offset(12, 14.2), const Offset(14.5, 17.9), stroke..strokeWidth = 1.6);

      case MadeenaGlyph.zikrMode:
        // Karnay + tovush to'lqinlari + oltin x3
        final spk = Path()
          ..moveTo(3.8, 9.6)
          ..lineTo(7.4, 9.6)
          ..lineTo(11.6, 6.2)
          ..lineTo(11.6, 17.8)
          ..lineTo(7.4, 14.4)
          ..lineTo(3.8, 14.4)
          ..close();
        canvas.drawPath(spk, soft);
        canvas.drawPath(spk, stroke);
        canvas.drawArc(const Rect.fromLTWH(10.6, 8.6, 5.2, 6.8), -0.9, 1.8, false, thin);
        canvas.drawArc(const Rect.fromLTWH(11.8, 6.6, 6.6, 10.8), -0.85, 1.7, false, thin);
        // Oltin x3 belgisi
        canvas.drawLine(const Offset(14.4, 17.5), const Offset(16.6, 19.7), goldStroke..strokeWidth = 1.35);
        canvas.drawLine(const Offset(16.6, 17.5), const Offset(14.4, 19.7), goldStroke..strokeWidth = 1.35);
        final tp = TextPainter(
          text: TextSpan(
            text: '3',
            style: TextStyle(color: accent, fontSize: 6.4, fontWeight: FontWeight.w800, height: 1.0),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, const Offset(17.7, 15.6));

      case MadeenaGlyph.city:
        // Masjidun Nabawi ilhomidagi gumbaz + minora + oltin hilol
        final base = Path()
          ..moveTo(3.6, 19.6)
          ..lineTo(3.6, 14.4)
          ..lineTo(14.6, 14.4)
          ..lineTo(14.6, 19.6);
        canvas.drawPath(base, soft);
        canvas.drawPath(base, stroke);
        // Gumbaz
        final dome = Path()
          ..moveTo(5.0, 14.4)
          ..quadraticBezierTo(5.2, 9.6, 9.1, 8.0)
          ..quadraticBezierTo(13.0, 9.6, 13.2, 14.4);
        canvas.drawPath(dome, Paint()..color = primary.withValues(alpha: 0.24));
        canvas.drawPath(dome, stroke);
        // Eshik arkasi
        canvas.drawPath(
          Path()
            ..moveTo(7.8, 19.6)
            ..lineTo(7.8, 17.0)
            ..arcToPoint(const Offset(10.4, 17.0), radius: const Radius.circular(1.3))
            ..lineTo(10.4, 19.6),
          thin,
        );
        // Minora
        canvas.drawRect(const Rect.fromLTWH(16.6, 8.4, 2.8, 11.2), soft);
        canvas.drawRect(const Rect.fromLTWH(16.6, 8.4, 2.8, 11.2), stroke..strokeWidth = 1.45);
        final spire = Path()
          ..moveTo(16.3, 8.4)
          ..lineTo(18.0, 4.4)
          ..lineTo(19.7, 8.4)
          ..close();
        canvas.drawPath(spire, stroke..strokeWidth = 1.4);
        // Asos
        canvas.drawLine(const Offset(2.6, 19.6), const Offset(21.4, 19.6), stroke);
        // Gumbaz ustida oltin hilol
        _drawCrescent(canvas, const Offset(9.1, 5.4), 1.65, accent);

      case MadeenaGlyph.backup:
        // Bulut + yuqoriga strelka + oltin uchqun
        _drawCloud(canvas, stroke, soft);
        canvas.drawLine(const Offset(12, 19.8), const Offset(12, 12.6), stroke..strokeWidth = 1.65);
        canvas.drawPath(
          Path()
            ..moveTo(9.2, 15.1)
            ..lineTo(12, 12.3)
            ..lineTo(14.8, 15.1),
          stroke..strokeWidth = 1.65,
        );
        canvas.drawArc(const Rect.fromLTWH(10.2, 8.2, 5.2, 4.2), -0.6, 1.3, false, goldStroke..strokeWidth = 1.35);

      case MadeenaGlyph.restore:
        // Bulut + pastga strelka + oltin aksent
        _drawCloud(canvas, stroke, soft);
        canvas.drawLine(const Offset(12, 11.6), const Offset(12, 19.4), stroke..strokeWidth = 1.65);
        canvas.drawPath(
          Path()
            ..moveTo(9.2, 16.9)
            ..lineTo(12, 19.7)
            ..lineTo(14.8, 16.9),
          stroke..strokeWidth = 1.65,
        );
        canvas.drawArc(const Rect.fromLTWH(10.2, 8.2, 5.2, 4.2), -0.6, 1.3, false, goldStroke..strokeWidth = 1.35);
    }

    canvas.restore();
  }

  void _drawCloud(Canvas canvas, Paint stroke, Paint soft) {
    final cloud = Path()
      ..moveTo(6.8, 16.2)
      ..cubicTo(4.0, 16.2, 3.0, 14.0, 3.6, 11.9)
      ..cubicTo(4.2, 10.0, 6.0, 9.2, 7.6, 9.3)
      ..cubicTo(8.3, 6.2, 11.2, 4.8, 14.0, 5.6)
      ..cubicTo(16.6, 6.3, 18.0, 8.4, 18.1, 10.6)
      ..cubicTo(20.0, 10.9, 21.1, 12.6, 20.6, 14.4)
      ..cubicTo(20.2, 15.6, 19.0, 16.2, 17.4, 16.2)
      ..close();
    canvas.drawPath(cloud, soft);
    canvas.drawPath(cloud, stroke);
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Paint paint) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, paint);
  }

  void _drawCrescent(Canvas canvas, Offset c, double r, Color color, {double fillAlpha = 0.0}) {
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final inner = Path()..addOval(Rect.fromCircle(center: Offset(c.dx + r * 0.42, c.dy - r * 0.16), radius: r * 0.84));
    final crescent = Path.combine(PathOperation.difference, outer, inner);
    if (fillAlpha > 0) {
      canvas.drawPath(crescent, Paint()..color = color.withValues(alpha: fillAlpha));
      canvas.drawPath(
        crescent,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.55
          ..strokeJoin = StrokeJoin.round,
      );
    } else {
      canvas.drawPath(crescent, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _MadeenaIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.primary != primary || oldDelegate.accent != accent;
}
