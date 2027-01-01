// Masjidun Nabawi (Al-Masjid an-Nabawi) dizayn palitrasi:
// Yashil Gumbaz (#1B4D3E), Madina oq marmari (#FBF9F4 / #FFFFFF),
// Oltin eshiklar va hilol (#B68D40) hamda Tungi hovli (#0C1613).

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
    bg: Color(0xFFFBF9F4),
    card: Color(0xFFFFFFFF),
    tx: Color(0xFF16211D),
    mu: Color(0xFF5C6964),
    mut: Color(0xFF5C6964),
    ac: Color(0xFF1B4D3E),
    onAc: Color(0xFFFFFFFF),
    bd: Color(0xFFEFECE4),
    fg: Color(0xFF16211D),
    gold: Color(0xFFB08840),
    hi: Color(0xFFB68D40),
    rd: Color(0xFFB33F32),
    wbd: Color(0x00000000),
    wic: Color(0x00000000),
    wsel: Color(0xFFEFECE4),
    lockKey: Color(0x141B4D3E),
    lockKeyHighlight: Color(0x2E1B4D3E),
    lockLine: Color(0x4D1B4D3E),
    lockErr: Color(0xFFB33F32),
    lockPill: Color(0x1A1B4D3E),
    trackerRing: Color(0x731B4D3E),
    trackerRing2: Color(0xBF1B4D3E),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0x121B4D3E), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  static const AppTokens dark = AppTokens(
    bg: Color(0xFF0C1613),
    card: Color(0xFF14241F),
    tx: Color(0xFFF2EFE9),
    mu: Color(0xFF9FB0A9),
    mut: Color(0xFF9FB0A9),
    ac: Color(0xFF3FA37C),
    onAc: Color(0xFF0C1613),
    bd: Color(0xFF1D332C),
    fg: Color(0xFFF2EFE9),
    gold: Color(0xFFD8B467),
    hi: Color(0xFFD8B467),
    rd: Color(0xFFD96457),
    wbd: Color(0xFF1D332C),
    wic: Color(0xFF6F857D),
    wsel: Color(0xFF1D332C),
    lockKey: Color(0x12F2EFE9),
    lockKeyHighlight: Color(0x2BF2EFE9),
    lockLine: Color(0x38F2EFE9),
    lockErr: Color(0xFFF2A08A),
    lockPill: Color(0x17F2EFE9),
    trackerRing: Color(0x739FB0A9),
    trackerRing2: Color(0xBF9FB0A9),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0x45000000), blurRadius: 20, offset: Offset(0, 8)),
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
