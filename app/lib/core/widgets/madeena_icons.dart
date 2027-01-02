import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/theme/app_tokens.dart';
part 'madeena_icon_painter.dart';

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
  final String? semanticLabel;
  final Color? primary;
  final Color? accent;

  const MadeenaIcon(
    this.glyph, {
    super.key,
    this.size = 21,
    this.primary,
    this.accent,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = primary ?? t.ac;
    final a = accent ?? t.gold;
    final iconWidget = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MadeenaIconPainter(glyph: glyph, primary: p, accent: a),
      ),
    );
    final label = semanticLabel;
    if (label == null || label.isEmpty) return ExcludeSemantics(child: iconWidget);
    return Semantics(label: label, image: true, child: iconWidget);
  }
}

