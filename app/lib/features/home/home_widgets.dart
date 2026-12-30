part of 'home_screen.dart';

class _HadithCard extends StatefulWidget {
  final AppTokens tokens;
  final HadithItem hadith;
  const _HadithCard({required this.tokens, required this.hadith});

  @override
  State<_HadithCard> createState() => _HadithCardState();
}

class _HadithCardState extends State<_HadithCard> {
  bool _open = false; // tarjima to'liq ochilganmi

  @override
  Widget build(BuildContext context) {
    final t = widget.tokens;
    final hadith = widget.hadith;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final arabicColor = dark ? AppColors.cFFF4E8C1 : t.ac;
    final goldBorder = t.gold.withValues(alpha: dark ? 0.45 : 0.48);

    return GestureDetector(
      onTap: () => setState(() => _open = !_open),
      child: Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [AppColors.cFF123429, AppColors.cFF091E18]
              : const [AppColors.cFFFFFFFF, AppColors.cFFECF4EF],
        ),
        borderRadius: BorderRadius.circular(t.radius),
        border: Border.all(color: t.ac.withValues(alpha: dark ? 0.55 : 0.35)),
        boxShadow: t.cardShadow,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.radius - 5),
          border: Border.all(color: goldBorder, width: 1.1),
        ),
        child: CustomPaint(
          painter: _GirihPainter(
            (dark ? t.gold : t.ac).withValues(alpha: dark ? 0.06 : 0.06),
          ),
          child: Stack(
            children: [
              Positioned(top: 0, left: 0, child: _CornerMark(color: t.gold)),
              Positioned(top: 0, right: 0, child: Transform.flip(flipX: true, child: _CornerMark(color: t.gold))),
              Positioned(bottom: 0, left: 0, child: Transform.flip(flipY: true, child: _CornerMark(color: t.gold))),
              Positioned(
                bottom: 0,
                right: 0,
                child: Transform.flip(flipX: true, flipY: true, child: _CornerMark(color: t.gold)),
              ),
              Column(
                children: [
                  _GreenDomeMark(domeColor: t.ac, goldColor: t.gold),
                  const SizedBox(height: 8),
                  Text(
                    hadith.arabic,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'AmiriQuran',
                      color: arabicColor,
                      fontSize: 18,
                      height: 1.65,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Divider(color: goldBorder, thickness: 1)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Transform.rotate(
                          angle: 0.785398,
                          child: Container(
                            width: 6.5,
                            height: 6.5,
                            color: t.gold,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: goldBorder, thickness: 1)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hadith.translation,
                    textAlign: TextAlign.center,
                    maxLines: _open ? null : 3,
                    overflow: _open ? null : TextOverflow.ellipsis,
                    style: TextStyle(
                      color: t.tx,
                      fontSize: 13.2,
                      height: 1.48,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: t.wsel,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.ac.withValues(alpha: 0.22)),
                    ),
                    child: Text(
                      hadith.source,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: dark ? t.gold : t.ac,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  final String name;
  final String time;
  final String countdown;
  final VoidCallback onTap;

  const _NextPrayerCard({
    required this.name,
    required this.time,
    required this.countdown,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [AppColors.cFF123B2D, AppColors.cFF0B251C]
                  : const [AppColors.cFF0E6245, AppColors.cFF094732],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: t.gold.withValues(alpha: dark ? 0.32 : 0.18)),
            boxShadow: t.cardShadow,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Keyingi namoz: $name',
                      style: const TextStyle(
                        color: AppColors.cFFD5EBE1,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      time,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: t.gold,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  countdown,
                  style: const TextStyle(
                    color: AppColors.cFF182822,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionsRow extends StatelessWidget {
  final VoidCallback onDaloil;
  final VoidCallback onZikr;
  final VoidCallback onDates;
  final VoidCallback onTables;

  const _QuickActionsRow({
    required this.onDaloil,
    required this.onZikr,
    required this.onDates,
    required this.onTables,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget item(MadeenaGlyph glyph, String label, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: t.wsel,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.ac.withValues(alpha: 0.16)),
                  ),
                  alignment: Alignment.center,
                  child: MadeenaIcon(glyph, size: 24),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.tx,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        item(MadeenaGlyph.daloil, 'Daloil', onDaloil),
        item(MadeenaGlyph.zikr, 'Zikr', onZikr),
        item(MadeenaGlyph.dates, 'Sanalar', onDates),
        item(MadeenaGlyph.tables, 'Jadvallar', onTables),
      ],
    );
  }
}

/// Yashil Gumbaz kichik ramzi (Hadis kartasi tepasida).
class _GreenDomeMark extends StatelessWidget {
  final Color domeColor;
  final Color goldColor;
  const _GreenDomeMark({required this.domeColor, required this.goldColor});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 24,
      child: CustomPaint(
        painter: _GreenDomePainter(domeColor: domeColor, goldColor: goldColor),
      ),
    );
  }
}

class _GreenDomePainter extends CustomPainter {
  final Color domeColor;
  final Color goldColor;
  const _GreenDomePainter({required this.domeColor, required this.goldColor});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final base = Path()
      ..moveTo(cx - 9, 21)
      ..lineTo(cx - 9, 17)
      ..lineTo(cx + 9, 17)
      ..lineTo(cx + 9, 21)
      ..close();
    final dome = Path()
      ..moveTo(cx - 8, 17)
      ..quadraticBezierTo(cx - 8, 9.5, cx, 6)
      ..quadraticBezierTo(cx + 8, 9.5, cx + 8, 17)
      ..close();
    canvas.drawPath(base, Paint()..color = domeColor.withValues(alpha: 0.72));
    canvas.drawPath(dome, Paint()..color = domeColor);
    canvas.drawLine(
      Offset(cx - 9, 17),
      Offset(cx + 9, 17),
      Paint()
        ..color = goldColor
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(Offset(cx, 4.2), 1.5, Paint()..color = goldColor);
  }

  @override
  bool shouldRepaint(_GreenDomePainter old) => old.domeColor != domeColor || old.goldColor != goldColor;
}

/// Sarlavha ortidagi nozik Madina arkasi silueti.
class _MadinahArchPainter extends CustomPainter {
  final Color color;
  const _MadinahArchPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final cx = size.width / 2;
    final path = Path()
      ..moveTo(cx - 120, size.height)
      ..lineTo(cx - 120, 72)
      ..quadraticBezierTo(cx - 116, 18, cx, 8)
      ..quadraticBezierTo(cx + 116, 18, cx + 120, 72)
      ..lineTo(cx + 120, size.height);
    canvas.drawPath(path, p);
    final inner = Path()
      ..moveTo(cx - 102, size.height)
      ..lineTo(cx - 102, 76)
      ..quadraticBezierTo(cx - 98, 30, cx, 22)
      ..quadraticBezierTo(cx + 98, 30, cx + 102, 76)
      ..lineTo(cx + 102, size.height);
    canvas.drawPath(inner, p..strokeWidth = 1.1);
  }

  @override
  bool shouldRepaint(_MadinahArchPainter old) => old.color != color;
}

/// Nozik sakkiz qirrali girih naqshi.
class _GirihPainter extends CustomPainter {
  final Color color;
  const _GirihPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = color;
    const step = 44.0, r = 15.0;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var y = step / 2; y < size.height + r; y += step) {
      for (var x = step / 2; x < size.width + r; x += step) {
        final square = Rect.fromCircle(center: Offset.zero, radius: r);
        canvas.save();
        canvas.translate(x, y);
        canvas.drawRect(square, p);
        canvas.rotate(0.785398);
        canvas.drawRect(square, p);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GirihPainter old) => old.color != color;
}

class _CornerMark extends StatelessWidget {
  final Color color;
  const _CornerMark({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: color, width: 1.5),
          left: BorderSide(color: color, width: 1.5),
        ),
      ),
    );
  }
}
