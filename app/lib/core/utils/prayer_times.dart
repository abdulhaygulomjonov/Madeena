import 'dart:math' as math;

/// Toshkent uchun namoz vaqtlarini hisoblash (Sajda ilovasi jadvaliga moslangan).
/// Asr — Hanafiy (soya = 2x + ob'ekt bo'yi). Quyidagi sozlamalarni o'zgartirib
/// boshqa manbaga moslash mumkin (kk. [PrayerTimesCalculator.fajrAngle] va h.k.).
class PrayerTimesResult {
  final String fajr;
  final String sunrise;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;

  const PrayerTimesResult({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  List<Map<String, String>> toLiveList() => [
        {'n': 'Bomdod', 't': fajr},
        {'n': 'Quyosh', 't': sunrise},
        {'n': 'Peshin', 't': dhuhr},
        {'n': 'Asr', 't': asr},
        {'n': 'Shom', 't': maghrib},
        {'n': 'Xufton', 't': isha},
      ];
}

class PrayerTimesCalculator {
  PrayerTimesCalculator._();

  /// Bomdod va Xufton burchaklari (daraja).
  static const double fajrAngle = 15.0;
  static const double ishaAngle = 15.0;

  /// Peshin va Shom uchun daqiqa tuzatishlari (ehtiyot daqiqalari).
  static const double dhuhrOffsetMin = 0.0;
  static const double maghribOffsetMin = 5.0;

  static const double _d2r = math.pi / 180.0;
  static const double _r2d = 180.0 / math.pi;

  static double _sin(double d) => math.sin(d * _d2r);
  static double _cos(double d) => math.cos(d * _d2r);
  static double _tan(double d) => math.tan(d * _d2r);
  static double _arcsin(double x) => math.asin(x.clamp(-1.0, 1.0)) * _r2d;
  static double _arccos(double x) => math.acos(x.clamp(-1.0, 1.0)) * _r2d;
  static double _arccot(double x) => math.atan(1.0 / x) * _r2d;

  static double _fixAngle(double a) {
    var r = a % 360.0;
    if (r < 0) r += 360.0;
    return r;
  }

  static double _fixHour(double h) {
    var r = h % 24.0;
    if (r < 0) r += 24.0;
    return r;
  }

  static PrayerTimesResult calculate(
    DateTime date, {
    double lat = 41.2995, // Toshkent
    double lng = 69.2401,
    double tz = 5.0,
  }) {
    final y = date.year;
    final m = date.month;
    final d = date.day;
    final yy = m <= 2 ? y - 1 : y;
    final mm = m <= 2 ? m + 12 : m;
    final a = (yy / 100).floor();
    final b = 2 - a + (a / 4).floor();
    final jd = (365.25 * (yy + 4716)).floor() +
        (30.6001 * (mm + 1)).floor() +
        d +
        b -
        1524.5;

    final dDays = jd - 2451545.0;
    final g = _fixAngle(357.529 + 0.98560028 * dDays);
    final q = _fixAngle(280.459 + 0.98564736 * dDays);
    final l = _fixAngle(q + 1.915 * _sin(g) + 0.020 * _sin(2 * g));
    final e = 23.439 - 0.00000036 * dDays;
    final ra = math.atan2(_cos(e) * _sin(l), _cos(l)) * _r2d / 15.0;
    final eqt = q / 15.0 - _fixHour(ra);
    final decl = _arcsin(_sin(e) * _sin(l));

    final midDay = _fixHour(12.0 + tz - lng / 15.0 - eqt);

    double sunAngleTime(double angle, bool ccw) {
      final num = -_sin(angle) - _sin(lat) * _sin(decl);
      final den = _cos(lat) * _cos(decl);
      final t = _arccos(num / den) / 15.0;
      return midDay + (ccw ? -t : t);
    }

    double asrTime(double factor) {
      final angle = -_arccot(factor + _tan((lat - decl).abs()));
      return sunAngleTime(angle, false);
    }

    String fmt(double hours) {
      final h = _fixHour(hours + 0.5 / 60.0);
      final hh = h.floor();
      final mm2 = ((h - hh) * 60.0).floor();
      return '${hh.toString().padLeft(2, '0')}:${mm2.toString().padLeft(2, '0')}';
    }

    return PrayerTimesResult(
      fajr: fmt(sunAngleTime(fajrAngle, true)),
      sunrise: fmt(sunAngleTime(0.833, true)),
      dhuhr: fmt(midDay + dhuhrOffsetMin / 60.0),
      asr: fmt(asrTime(2.0)), // Hanafiy Asr
      maghrib: fmt(sunAngleTime(0.833, false) + maghribOffsetMin / 60.0),
      isha: fmt(sunAngleTime(ishaAngle, false)),
    );
  }
}
