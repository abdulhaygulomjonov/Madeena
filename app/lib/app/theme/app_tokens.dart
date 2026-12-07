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
    bg: Color(0xFFF5EADB),
    card: Color(0xFFFFF9F0),
    tx: Color(0xFF14181F),
    mu: Color(0xFF6F6150),
    mut: Color(0xFF6F6150),
    ac: Color(0xFF7B482B),
    onAc: Color(0xFFFFF8EE),
    bd: Color(0xFFE4CCB4),
    fg: Color(0xFF14181F),
    gold: Color(0xFFC8804E),
    hi: Color(0xFFC8804E),
    rd: Color(0xFFA8412A),
    wbd: Color(0x00000000),
    wic: Color(0x00000000),
    wsel: Color(0x1F7B482B),
    lockKey: Color(0x147B482B),
    lockKeyHighlight: Color(0x2E7B482B),
    lockLine: Color(0x4D7B482B),
    lockErr: Color(0xFFC45C42),
    lockPill: Color(0x1A7B482B),
    trackerRing: Color(0x73786950),
    trackerRing2: Color(0xBF786950),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0x0D7B482B), blurRadius: 2, offset: Offset(0, 1)),
      BoxShadow(color: Color(0x177B482B), blurRadius: 28, offset: Offset(0, 10)),
    ],
  );

  static const AppTokens dark = AppTokens(
    bg: Color(0xFF0C121E),
    card: Color(0xFF172030),
    tx: Color(0xFFF1DFCB),
    mu: Color(0xFFB1977E),
    mut: Color(0xFFB1977E),
    ac: Color(0xFFD9915A),
    onAc: Color(0xFF0C121E),
    bd: Color(0xFF2A3646),
    fg: Color(0xFFF1DFCB),
    gold: Color(0xFFC8804E),
    hi: Color(0xFFC8804E),
    rd: Color(0xFFA8412A),
    wbd: Color(0xFF2A3646),
    wic: Color(0xFF806A52),
    wsel: Color(0x1FC8804E),
    lockKey: Color(0x12F1DFCB),
    lockKeyHighlight: Color(0x2BF1DFCB),
    lockLine: Color(0x38F1DFCB),
    lockErr: Color(0xFFF2A08A),
    lockPill: Color(0x17F1DFCB),
    trackerRing: Color(0x73786950),
    trackerRing2: Color(0xBF786950),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0xFF2A3646), blurRadius: 0, spreadRadius: 1),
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
