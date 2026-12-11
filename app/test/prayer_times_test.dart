import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/utils/prayer_times.dart';

int _m(String s) => int.parse(s.substring(0, 2)) * 60 + int.parse(s.substring(3));

void _near(PrayerTimesResult r, List<String> exp, {int tol = 1}) {
  // Tartib: bomdod, quyosh, peshin, asr, shom, xufton. Quyosh (null) tekshirilmaydi.
  final got = [r.fajr, r.sunrise, r.dhuhr, r.asr, r.maghrib, r.isha];
  for (var i = 0; i < 6; i++) {
    if (exp[i].isEmpty) continue;
    expect((_m(got[i]) - _m(exp[i])).abs(), lessThanOrEqualTo(tol), reason: 'index $i: ${got[i]} vs ${exp[i]}');
  }
}

void main() {
  // Manba: O'zbekiston Musulmonlar idorasi jadvallari (±1 daqiqa).
  test('Toshkent 12 dekabr 2026 (Idora jadvali)', () {
    _near(PrayerTimesCalculator.calculate(DateTime(2026, 12, 12)), ['06:14', '', '12:22', '15:13', '16:59', '18:17']);
  });

  test('Toshkent 12 yanvar 2026 (muslim.uz)', () {
    _near(PrayerTimesCalculator.calculate(DateTime(2026, 1, 12)), ['06:24', '07:48', '12:36', '15:34', '17:19', '18:37']);
  });

  test('Boshqa shaharlar 12 dekabr 2026 (Idora jadvali)', () {
    final cities = <(double, double, List<String>)>[
      (39.6542, 66.9597, ['06:20', '', '12:31', '15:28', '17:13', '18:29']), // Samarqand
      (40.7821, 72.3442, ['06:00', '', '12:09', '15:02', '16:48', '18:05']), // Andijon
      (39.7747, 64.4286, ['06:30', '', '12:41', '15:38', '17:23', '18:39']), // Buxoro
      (42.4531, 59.6103, ['06:54', '', '13:00', '15:47', '17:34', '18:53']), // Nukus
      (37.2242, 67.2783, ['06:15', '', '12:30', '15:35', '17:19', '18:31']), // Termiz
    ];
    for (final c in cities) {
      _near(PrayerTimesCalculator.calculate(DateTime(2026, 12, 12), lat: c.$1, lng: c.$2), c.$3);
    }
  });
}
