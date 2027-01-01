import 'package:flutter/material.dart';
import '../../features/focus/focus_data.dart';
import 'app_tokens.dart';

class AppTheme {
  AppTheme._();

  static final Map<String, ThemeData> _cache = {};

  static ThemeData build({
    required Brightness brightness,
    String colorTheme = 'std',
  }) {
    return _cache.putIfAbsent(
      '${brightness.index}|$colorTheme',
      () => _build(brightness: brightness, colorTheme: colorTheme),
    );
  }

  static ThemeData _build({
    required Brightness brightness,
    required String colorTheme,
  }) {
    final baseTokens = brightness == Brightness.dark ? AppTokens.dark : AppTokens.light;
    final tokens = _tint(baseTokens, brightness, colorTheme);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: tokens.ac,
      onPrimary: tokens.onAc,
      secondary: tokens.gold,
      onSecondary: brightness == Brightness.dark ? const Color(0xFF0C1613) : const Color(0xFF16211D),
      error: tokens.rd,
      onError: Colors.white,
      surface: tokens.card,
      onSurface: tokens.tx,
    );

    final dark = brightness == Brightness.dark;
    final primary = tokens.ac;
    final gold = tokens.hi;
    final onPrimary = tokens.onAc;
    final pill = dark ? const Color(0xFF1D332C) : const Color(0xFFEFECE4);
    final side = BorderSide(color: tokens.bd);
    RoundedRectangleBorder round(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
    OutlineInputBorder input(Color c, [double w = 1]) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));
    WidgetStateProperty<Color?> on(Color selected, [Color? other]) =>
        WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? selected : other);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.bg,
      cardColor: tokens.card,
      dividerColor: tokens.bd,
      fontFamily: 'BricolageGrotesque',
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: tokens.tx, fontSize: 15),
        bodyMedium: TextStyle(color: tokens.tx, fontSize: 14),
        bodySmall: TextStyle(color: tokens.mu, fontSize: 12),
        titleLarge: TextStyle(
          color: tokens.tx,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: tokens.tx,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.bg,
        foregroundColor: tokens.tx,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: tokens.card,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(tokens.radius), side: side),
      ),
      dialogTheme: DialogThemeData(backgroundColor: tokens.card, surfaceTintColor: Colors.transparent, shape: round(24)),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: tokens.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      popupMenuTheme: PopupMenuThemeData(color: tokens.card, surfaceTintColor: Colors.transparent, shape: round(18)),
      drawerTheme: DrawerThemeData(backgroundColor: tokens.bg),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.card,
        border: input(tokens.bd),
        enabledBorder: input(tokens.bd),
        focusedBorder: input(primary, 1.6),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(backgroundColor: primary, foregroundColor: onPrimary, shape: const StadiumBorder()),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: tokens.ac)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: primary, foregroundColor: onPrimary),
      chipTheme: ChipThemeData(backgroundColor: pill, selectedColor: gold, side: side, shape: const StadiumBorder()),
      checkboxTheme: CheckboxThemeData(fillColor: on(primary), checkColor: on(onPrimary), shape: const CircleBorder()),
      switchTheme: SwitchThemeData(trackColor: on(primary, pill), thumbColor: on(onPrimary, tokens.mu)),
      sliderTheme: SliderThemeData(activeTrackColor: primary, thumbColor: gold, inactiveTrackColor: pill),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
      extensions: [tokens],
    );
  }

  static AppTokens _tint(AppTokens base, Brightness b, String id) {
    final found = kColorThemes.where((e) => e.$1 == id);
    if (found.isEmpty) return base;
    final c = found.first.$3;
    final hsl = HSLColor.fromColor(c);
    final dark = b == Brightness.dark;
    final ac = dark ? c : hsl.withSaturation(hsl.saturation.clamp(0.0, 0.6)).withLightness(0.34).toColor();
    final hi = dark ? hsl.withLightness((hsl.lightness - 0.06).clamp(0.0, 1.0)).toColor() : c;
    return base.copyWith(
      ac: ac,
      hi: hi,
      gold: hi,
      onAc: dark ? const Color(0xFF0C1613) : const Color(0xFFFFFFFF),
      wsel: (dark ? c : ac).withValues(alpha: 0.14),
    );
  }

  /// Resolves `auto` theme mode using `dk` (default 19:00) and `lt` (default 06:00)
  /// matching `autoDark()` in `block-01.js` verbatim.
  static bool isAutoDark(String dk, String lt, [DateTime? now]) {
    final n = now ?? DateTime.now();
    final cur = n.hour * 60 + n.minute;
    final a = _parseMinutes(dk);
    final b = _parseMinutes(lt);
    if (a == b) return false;
    return a < b ? (cur >= a && cur < b) : (cur >= a || cur < b);
  }

  static int _parseMinutes(String hhmm) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(hhmm);
    if (m == null) return 0;
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }
}
