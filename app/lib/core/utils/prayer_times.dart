import '../models/keys.dart';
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

  /// Jonli panel, vidjet, qulflash ekrani va bildirishnomalar uchun yagona ro'yxat:
  /// besh vaqt namoz (Quyosh namoz emas, shuning uchun kirmaydi).
  List<Map<String, String>> toLiveList() => [
        {K.n: 'Bomdod', K.t: fajr},
        {K.n: 'Peshin', K.t: dhuhr},
        {K.n: 'Asr', K.t: asr},
        {K.n: 'Shom', K.t: maghrib},
        {K.n: 'Xufton', K.t: isha},
      ];
}

/// O'zbekiston Musulmonlar idorasi jadvallariga moslangan hisob (Toshkent va boshqa shaharlar).
/// Usul Idora jadvallarining 13 shahri (12-dekabr 2026), Toshkentning 12-yanvar va 2-may
/// 2026 kunlari bilan solishtirib topilgan:
///  - quyosh holati NOAA aniq formulalari bilan hisoblanadi;
///  - Bomdod: quyosh ufqdan 15° pastda bo'lgan paytdan 3 daqiqa oldin;
///  - Peshin: tush vaqtidan 5 daqiqa keyin;
///  - Asr: Hanafiy (soya 2x + buyum bo'yi), qo'shimcha tuzatishsiz;
///  - Shom: quyosh botishidan 5 daqiqa keyin;
///  - Xufton: quyosh ufqdan 15° pastda;
///  - natija eng yaqin daqiqagacha yaxlitlanadi.
/// Quyosh chiqishi aniq hisoblanadi (Idora saytidagi kabi); u ilovada ko'rsatilmaydi.
/// O'zbekistonning yirik shaharlari (namoz vaqtlari hisobi uchun koordinatalar).
class PrayerCity {
  final String id;
  final String name;
  final double lat;
  final double lng;
  const PrayerCity(this.id, this.name, this.lat, this.lng);
}

const List<PrayerCity> kPrayerCities = [
  PrayerCity('tashkent', 'Toshkent', 41.2995, 69.2401),
  PrayerCity('samarkand', 'Samarqand', 39.6542, 66.9597),
  PrayerCity('bukhara', 'Buxoro', 39.7747, 64.4286),
  PrayerCity('andijan', 'Andijon', 40.7821, 72.3442),
  PrayerCity('namangan', 'Namangan', 40.9983, 71.6726),
  PrayerCity('fergana', 'Farg‘ona', 40.3864, 71.7864),
  PrayerCity('nukus', 'Nukus', 42.4531, 59.6103),
  PrayerCity('urgench', 'Urganch', 41.5500, 60.6333),
  PrayerCity('termez', 'Termiz', 37.2242, 67.2783),
  PrayerCity('qarshi', 'Qarshi', 38.8606, 65.7891),
  PrayerCity('navoi', 'Navoiy', 40.0844, 65.3792),
  PrayerCity('jizzakh', 'Jizzax', 40.1158, 67.8422),
  PrayerCity('gulistan', 'Guliston', 40.4897, 68.7842),
];

/// Tanlangan shahar (sozlamalarda o'zgartiriladi, ilova ishga tushganda yuklanadi).
/// Butun ilova (bosh sahifa, bildirishnomalar, vidjet, qulf ekrani) shu joydan oladi.
class PrayerLocation {
  PrayerLocation._();
  static const String prefKey = 'prayer-city';
  static PrayerCity current = kPrayerCities.first;

  static const String customKey = 'pg-prayer-custom'; // "lat,lng"
  static const String adjustKey = 'pg-prayer-adjust'; // 5 ta daqiqa

  static PrayerCity? custom;

  /// Bomdod, Peshin, Asr, Shom, Xufton uchun daqiqa tuzatishlari.
  static List<int> adjust = List<int>.filled(5, 0);

  static PrayerCity byId(String? id) => id == 'custom' && custom != null
      ? custom!
      : kPrayerCities.firstWhere((c) => c.id == id, orElse: () => kPrayerCities.first);

  /// Saqlangan shahar topilmadi (jim Toshkentga o'tib ketmasin).
  static bool unknown(String? id) => id != null && byId(id).id != id;

  /// Hisob UTC+5 ga mo'ljallangan, shuning uchun faqat O'zbekiston hududi.
  static PrayerCity? parseCustom(String? raw) {
    final p = (raw ?? '').split(',');
    if (p.length != 2) return null;
    final lat = double.tryParse(p[0].trim()), lng = double.tryParse(p[1].trim());
    if (lat == null || lng == null || !(lat >= 37 && lat <= 46) || !(lng >= 56 && lng <= 74)) return null;
    return PrayerCity('custom', 'Mening joyim', lat, lng);
  }

  static void load(String? id, String? customRaw, String? adjustRaw) {
    custom = parseCustom(customRaw);
    final a = (adjustRaw ?? '').split(',').map(int.tryParse).toList();
    adjust = List<int>.generate(5, (i) => a.length == 5 ? (a[i] ?? 0).clamp(-30, 30) : 0);
    current = byId(id);
  }
}

class PrayerTimesCalculator {
  PrayerTimesCalculator._();

  /// Bomdod va Xufton burchaklari (daraja).
  static const double fajrAngle = 15.0;
  static const double ishaAngle = 15.0;

  /// Daqiqa tuzatishlari (ehtiyot daqiqalari). Bomdod manfiy: Idora jadvalida erta.
  static const double fajrOffsetMin = -3.0;
  static const double dhuhrOffsetMin = 5.0;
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

  /// Quyosh og'ishi (daraja) va vaqt tenglamasi (daqiqa) — NOAA formulalari.
  static (double, double) _sun(int y, int m, int d, double hourUt) {
    final yy = m <= 2 ? y - 1 : y;
    final mm = m <= 2 ? m + 12 : m;
    final a = yy ~/ 100;
    final b = 2 - a + a ~/ 4;
    final jd = (365.25 * (yy + 4716)).floor() + (30.6001 * (mm + 1)).floor() + d + b - 1524.5 + hourUt / 24.0;
    final t = (jd - 2451545.0) / 36525.0;
    final l0 = _fixAngle(280.46646 + t * (36000.76983 + t * 0.0003032));
    final mA = _fixAngle(357.52911 + t * (35999.05029 - 0.0001537 * t));
    final e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t);
    final c = _sin(mA) * (1.914602 - t * (0.004817 + 0.000014 * t)) +
        _sin(2 * mA) * (0.019993 - 0.000101 * t) +
        _sin(3 * mA) * 0.000289;
    final om = 125.04 - 1934.136 * t;
    final lam = l0 + c - 0.00569 - 0.00478 * _sin(om);
    final eps0 = 23.0 + (26.0 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60.0) / 60.0;
    final eps = eps0 + 0.00256 * _cos(om);
    final decl = _arcsin(_sin(eps) * _sin(lam));
    final yv = _tan(eps / 2) * _tan(eps / 2);
    final l0r = l0 * _d2r, mr = mA * _d2r;
    final eqt = 4 *
        _r2d *
        (yv * math.sin(2 * l0r) -
            2 * e * math.sin(mr) +
            4 * e * yv * math.sin(mr) * math.cos(2 * l0r) -
            0.5 * yv * yv * math.sin(4 * l0r) -
            1.25 * e * e * math.sin(2 * mr));
    return (decl, eqt);
  }

  static PrayerTimesResult calculate(
    DateTime date, {
    double? lat, // berilmasa: tanlangan shahar (standart Toshkent)
    double? lng,
    double tz = 5.0,
  }) {
    final city = PrayerLocation.current;
    final lat0 = lat ?? city.lat;
    final lng0 = lng ?? city.lng;
    final (decl, eqt) = _sun(date.year, date.month, date.day, 12.0 - tz);
    final mid = _fixHour(12.0 + tz - lng0 / 15.0 - eqt / 60.0);

    double sunAngleTime(double angle, bool ccw) {
      final num = -_sin(angle) - _sin(lat0) * _sin(decl);
      final den = _cos(lat0) * _cos(decl);
      final t = _arccos(num / den) / 15.0;
      return mid + (ccw ? -t : t);
    }

    double asrTime(double factor) {
      final angle = -_arccot(factor + _tan((lat0 - decl).abs()));
      return sunAngleTime(angle, false);
    }

    // Eng yaqin daqiqagacha yaxlitlash.
    String fmt(double hours) {
      final total = (hours * 60.0 + 0.5).floor() % 1440;
      final hh = total ~/ 60, mm = total % 60;
      return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
    }

    final adj = lat == null && lng == null ? PrayerLocation.adjust : const [0, 0, 0, 0, 0];

    return PrayerTimesResult(
      fajr: fmt(sunAngleTime(fajrAngle, true) + (fajrOffsetMin + adj[0]) / 60.0),
      sunrise: fmt(sunAngleTime(0.833, true)),
      dhuhr: fmt(mid + (dhuhrOffsetMin + adj[1]) / 60.0),
      asr: fmt(asrTime(2.0) + adj[2] / 60.0), // Hanafiy Asr
      maghrib: fmt(sunAngleTime(0.833, false) + (maghribOffsetMin + adj[3]) / 60.0),
      isha: fmt(sunAngleTime(ishaAngle, false) + adj[4] / 60.0),
    );
  }
}
