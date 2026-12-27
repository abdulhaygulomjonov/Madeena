// GENERATED FROM index.html CSS — DO NOT EDIT BY HAND.
// Programmatically extracted from :root and [data-theme="dark"] <style> blocks.

import 'package:flutter/material.dart';

@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  final Color bg;
  final Color card;
  final Color tx;
  final Color mu;
  final Color mut;
  final Color ac;
  final Color onAc;
  final Color bd;
  final Color fg;
  final Color gold;
  final Color hi;
  final Color rd;
  final Color wbd;
  final Color wic;
  final Color wsel;
  final Color lockKey;
  final Color lockKeyHighlight;
  final Color lockLine;
  final Color lockErr;
  final Color lockPill;
  final Color trackerRing;
  final Color trackerRing2;
  final double radius;
  final List<BoxShadow> cardShadow;

  const AppTokens({
    required this.bg,
    required this.card,
    required this.tx,
    required this.mu,
    required this.mut,
    required this.ac,
    required this.onAc,
    required this.bd,
    required this.fg,
    required this.gold,
    required this.hi,
    required this.rd,
    required this.wbd,
    required this.wic,
    required this.wsel,
    required this.lockKey,
    required this.lockKeyHighlight,
    required this.lockLine,
    required this.lockErr,
    required this.lockPill,
    required this.trackerRing,
    required this.trackerRing2,
    required this.radius,
    required this.cardShadow,
  });

  static const AppTokens light = AppTokens(
    bg: Color(0xFFFAF5EA),
    card: Color(0xFFFFFDF8),
    tx: Color(0xFF3E330A),
    mu: Color(0xFF7A6A42),
    mut: Color(0xFF7A6A42),
    ac: Color(0xFF7A5E12),
    onAc: Color(0xFFFFFDF8),
    bd: Color(0xFFE8D7B0),
    fg: Color(0xFF3E330A),
    gold: Color(0xFFE8B84A),
    hi: Color(0xFFE8B84A),
    rd: Color(0xFFA8412A),
    wbd: Color(0x00000000),
    wic: Color(0x00000000),
    wsel: Color(0x29E8B84A),
    lockKey: Color(0x147A5E12),
    lockKeyHighlight: Color(0x2E7A5E12),
    lockLine: Color(0x4D7A5E12),
    lockErr: Color(0xFFC45C42),
    lockPill: Color(0x1A7A5E12),
    trackerRing: Color(0x737A6A42),
    trackerRing2: Color(0xBF7A6A42),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0x147A5E12), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  static const AppTokens dark = AppTokens(
    bg: Color(0xFF171509),
    card: Color(0xFF25200F),
    tx: Color(0xFFFFF3D8),
    mu: Color(0xFFC7B98E),
    mut: Color(0xFFC7B98E),
    ac: Color(0xFFE8B84A),
    onAc: Color(0xFF171509),
    bd: Color(0xFF3D3316),
    fg: Color(0xFFFFF3D8),
    gold: Color(0xFFE8B84A),
    hi: Color(0xFFE8B84A),
    rd: Color(0xFFA8412A),
    wbd: Color(0xFF3D3316),
    wic: Color(0xFF8C7C4E),
    wsel: Color(0x29E8B84A),
    lockKey: Color(0x12FFF3D8),
    lockKeyHighlight: Color(0x2BFFF3D8),
    lockLine: Color(0x38FFF3D8),
    lockErr: Color(0xFFF2A08A),
    lockPill: Color(0x17FFF3D8),
    trackerRing: Color(0x73C7B98E),
    trackerRing2: Color(0xBFC7B98E),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0x40000000), blurRadius: 20, offset: Offset(0, 8)),
    ],
  );

  @override
  AppTokens copyWith({
    Color? bg,
    Color? card,
    Color? tx,
    Color? mu,
    Color? mut,
    Color? ac,
    Color? onAc,
    Color? bd,
    Color? fg,
    Color? gold,
    Color? hi,
    Color? rd,
    Color? wbd,
    Color? wic,
    Color? wsel,
    Color? lockKey,
    Color? lockKeyHighlight,
    Color? lockLine,
    Color? lockErr,
    Color? lockPill,
    Color? trackerRing,
    Color? trackerRing2,
    double? radius,
    List<BoxShadow>? cardShadow,
  }) {
    return AppTokens(
      bg: bg ?? this.bg,
      card: card ?? this.card,
      tx: tx ?? this.tx,
      mu: mu ?? this.mu,
      mut: mut ?? this.mut,
      ac: ac ?? this.ac,
      onAc: onAc ?? this.onAc,
      bd: bd ?? this.bd,
      fg: fg ?? this.fg,
      gold: gold ?? this.gold,
      hi: hi ?? this.hi,
      rd: rd ?? this.rd,
      wbd: wbd ?? this.wbd,
      wic: wic ?? this.wic,
      wsel: wsel ?? this.wsel,
      lockKey: lockKey ?? this.lockKey,
      lockKeyHighlight: lockKeyHighlight ?? this.lockKeyHighlight,
      lockLine: lockLine ?? this.lockLine,
      lockErr: lockErr ?? this.lockErr,
      lockPill: lockPill ?? this.lockPill,
      trackerRing: trackerRing ?? this.trackerRing,
      trackerRing2: trackerRing2 ?? this.trackerRing2,
      radius: radius ?? this.radius,
      cardShadow: cardShadow ?? this.cardShadow,
    );
  }

  @override
  AppTokens lerp(covariant ThemeExtension<AppTokens>? other, double t) {
    if (other is! AppTokens) return this;
    return AppTokens(
      bg: Color.lerp(bg, other.bg, t)!,
      card: Color.lerp(card, other.card, t)!,
      tx: Color.lerp(tx, other.tx, t)!,
      mu: Color.lerp(mu, other.mu, t)!,
      mut: Color.lerp(mut, other.mut, t)!,
      ac: Color.lerp(ac, other.ac, t)!,
      onAc: Color.lerp(onAc, other.onAc, t)!,
      bd: Color.lerp(bd, other.bd, t)!,
      fg: Color.lerp(fg, other.fg, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      hi: Color.lerp(hi, other.hi, t)!,
      rd: Color.lerp(rd, other.rd, t)!,
      wbd: Color.lerp(wbd, other.wbd, t)!,
      wic: Color.lerp(wic, other.wic, t)!,
      wsel: Color.lerp(wsel, other.wsel, t)!,
      lockKey: Color.lerp(lockKey, other.lockKey, t)!,
      lockKeyHighlight: Color.lerp(lockKeyHighlight, other.lockKeyHighlight, t)!,
      lockLine: Color.lerp(lockLine, other.lockLine, t)!,
      lockErr: Color.lerp(lockErr, other.lockErr, t)!,
      lockPill: Color.lerp(lockPill, other.lockPill, t)!,
      trackerRing: Color.lerp(trackerRing, other.trackerRing, t)!,
      trackerRing2: Color.lerp(trackerRing2, other.trackerRing2, t)!,
      radius: radius + (other.radius - radius) * t,
      cardShadow: t < 0.5 ? cardShadow : other.cardShadow,
    );
  }
}

extension AppTokensContext on BuildContext {
  AppTokens get tokens => Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}
