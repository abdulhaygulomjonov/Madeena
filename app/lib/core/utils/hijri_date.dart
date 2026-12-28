/// Hijriy taqvim.
///
/// 1) Avval `_starts` jadvali ishlatiladi: har bir hijriy oyning 1-kuni qaysi
///    milodiy sanaga to'g'ri kelishi aniq yozilgan (rasmiy taqvim bo'yicha tekshirilgan).
///    Oy uzunligi = keyingi oy boshigacha bo'lgan kunlar (29 yoki 30).
/// 2) Jadvaldan tashqaridagi sanalar uchun — arifmetik (tabular) formula.
///
/// Yangi oylar e'lon qilinganda faqat `_starts` ga bitta qator qo'shiladi.
class HijriDate {
  final int year;
  final int month;
  final int day;

  const HijriDate(this.year, this.month, this.day);

  static const List<String> monthNamesUz = [
    'Muharram',
    'Safar',
    'Rabiul avval',
    'Rabius soni',
    'Jumadul avval',
    'Jumadis soni',
    'Rajab',
    'Sha’bon',
    'Ramazon',
    'Shavvol',
    'Zulqa’da',
    'Zulhijja',
  ];

  static String monthName(int m) => monthNamesUz[(m - 1).clamp(0, 11)];

  /// (hijriy yil, oy, milodiy 1-kun). Ketma-ket bo'lishi shart; oxirgi qator
  /// faqat oldingi oyning tugashini bildiradi.
  static final List<(int, int, DateTime)> _starts = [
    (1448, 7, DateTime(2026, 12, 10)), // Rajab — 30
    (1448, 8, DateTime(2027, 1, 9)), // Sha'bon — 30
    (1448, 9, DateTime(2027, 2, 8)), // Ramazon — 30
    (1448, 10, DateTime(2027, 3, 10)), // Shavvol — 29
    (1448, 11, DateTime(2027, 4, 8)), // Zulqa'da — 30
    (1448, 12, DateTime(2027, 5, 8)), // Zulhijja — 29
    (1449, 1, DateTime(2027, 6, 6)), // Muharram — 30
    (1449, 2, DateTime(2027, 7, 6)), // Safar — 29
    (1449, 3, DateTime(2027, 8, 4)), // Rabiul avval — 30
    (1449, 4, DateTime(2027, 9, 3)), // Rabius soni — 29
    (1449, 5, DateTime(2027, 10, 2)), // Jumadul avval — 30
    (1449, 6, DateTime(2027, 11, 1)), // Jumadis soni — 29
    (1449, 7, DateTime(2027, 11, 30)), // Rajab 1449 boshi (jadval chegarasi)
  ];

  static DateTime _d(DateTime g) => DateTime(g.year, g.month, g.day);
  static int _diff(DateTime a, DateTime b) =>
      DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;

  String formatUz() => '$day-${monthName(month)}, $year h.';

  static HijriDate fromGregorian(DateTime g) {
    final d = _d(g);
    if (!d.isBefore(_starts.first.$3) && d.isBefore(_starts.last.$3)) {
      for (var i = _starts.length - 2; i >= 0; i--) {
        final s = _starts[i];
        if (!d.isBefore(s.$3)) return HijriDate(s.$1, s.$2, _diff(d, s.$3) + 1);
      }
    }
    return _tabular(d);
  }

  /// Hijriy oyning 1-kuni (milodiy).
  static DateTime monthStart(int hy, int hm) {
    for (final s in _starts) {
      if (s.$1 == hy && s.$2 == hm) return s.$3;
    }
    // Formula bo'yicha taxminiy sana atrofidan qidiriladi.
    final approx = DateTime(2026, 12, 10).add(Duration(days: (((hy - 1448) * 12 + (hm - 7)) * 29.5306).round()));
    for (var k = -45; k <= 45; k++) {
      final g = DateTime(approx.year, approx.month, approx.day + k);
      final h = fromGregorian(g);
      if (h.year == hy && h.month == hm && h.day == 1) return g;
    }
    return approx;
  }

  /// Hijriy oy necha kun (29 yoki 30).
  static int monthLength(int hy, int hm) {
    final ny = hm == 12 ? hy + 1 : hy;
    final nm = hm == 12 ? 1 : hm + 1;
    final n = _diff(monthStart(ny, nm), monthStart(hy, hm));
    return (n == 29 || n == 30) ? n : 30;
  }

  static HijriDate _tabular(DateTime g) {
    final d = g.day;
    final m = g.month;
    final y = g.year;
    final jd = ((1461 * (y + 4800 + ((m - 14) ~/ 12))) ~/ 4) +
        ((367 * (m - 2 - 12 * ((m - 14) ~/ 12))) ~/ 12) -
        ((3 * ((y + 4900 + ((m - 14) ~/ 12)) ~/ 100)) ~/ 4) +
        d -
        32075;
    var l = jd - 1948440 + 10632;
    final n = ((l - 1) ~/ 10631);
    l = l - 10631 * n + 354;
    final j = (((10985 - l) ~/ 5316)) * (((50 * l) ~/ 17719)) +
        ((l ~/ 5670)) * (((43 * l) ~/ 15238));
    l = l -
        (((30 - j) ~/ 15)) * (((17719 * j) ~/ 50)) -
        ((j ~/ 16)) * (((15238 * j) ~/ 43)) +
        29;
    final hm = (24 * l) ~/ 709;
    final hd = l - ((709 * hm) ~/ 24);
    final hy = 30 * n + j - 30;
    return HijriDate(hy, hm, hd);
  }
}
