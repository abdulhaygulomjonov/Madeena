// Masjidun Nabawi (Al-Masjid an-Nabawi) dizayn palitrasi:
// Yashil Gumbaz (#0E6245), Madina oq marmari (#FAF8F3 / #FFFFFF),
// Oltin eshiklar va hilol (#C99A3B) hamda Tungi hovli (#081412).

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
    bg: Color(0xFFFAF8F3),
    card: Color(0xFFFFFFFF),
    tx: Color(0xFF182822),
    mu: Color(0xFF646B64),
    mut: Color(0xFF646B64),
    ac: Color(0xFF0E6245),
    onAc: Color(0xFFFFFFFF),
    bd: Color(0xFFE7F1EC),
    fg: Color(0xFF182822),
    gold: Color(0xFFC99A3B),
    hi: Color(0xFFC99A3B),
    rd: Color(0xFFB33F32),
    wbd: Color(0x00000000),
    wic: Color(0x00000000),
    wsel: Color(0xFFE7F1EC),
    lockKey: Color(0x140E6245),
    lockKeyHighlight: Color(0x2E0E6245),
    lockLine: Color(0x4D0E6245),
    lockErr: Color(0xFFB33F32),
    lockPill: Color(0x1A0E6245),
    trackerRing: Color(0x730E6245),
    trackerRing2: Color(0xBF0E6245),
    radius: 22.0,
    cardShadow: [
      BoxShadow(color: Color(0x120E6245), blurRadius: 24, offset: Offset(0, 8)),
    ],
  );

  static const AppTokens dark = AppTokens(
    bg: Color(0xFF081412),
    card: Color(0xFF10231E),
    tx: Color(0xFFF4F1E8),
    mu: Color(0xFF91A49D),
    mut: Color(0xFF91A49D),
    ac: Color(0xFF198761),
    onAc: Color(0xFFF4F1E8),
    bd: Color(0xFF1D3A31),
    fg: Color(0xFFF4F1E8),
    gold: Color(0xFFE0B44E),
    hi: Color(0xFFE0B44E),
    rd: Color(0xFFD96457),
    wbd: Color(0xFF1D3A31),
    wic: Color(0xFF6B857B),
    wsel: Color(0xFF173129),
    lockKey: Color(0x12F4F1E8),
    lockKeyHighlight: Color(0x2BF4F1E8),
    lockLine: Color(0x38F4F1E8),
    lockErr: Color(0xFFF2A08A),
    lockPill: Color(0x17F4F1E8),
    trackerRing: Color(0x7391A49D),
    trackerRing2: Color(0xBF91A49D),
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
