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

  test('tanlangan shahar standart hisobga ta’sir qiladi', () {
    final d = DateTime(2026, 12, 12);
    final prev = PrayerLocation.current;
    addTearDown(() => PrayerLocation.current = prev);

    PrayerLocation.current = PrayerLocation.byId('tashkent');
    final tosh = PrayerTimesCalculator.calculate(d);
    PrayerLocation.current = PrayerLocation.byId('nukus');
    final nukus = PrayerTimesCalculator.calculate(d);

    // Nukus Toshkentdan g'arbda: peshin kechroq bo'ladi.
    expect(_m(nukus.dhuhr), greaterThan(_m(tosh.dhuhr)));
    // Aniq koordinata berilsa, tanlangan shahar e'tiborga olinmaydi.
    expect(
      PrayerTimesCalculator.calculate(d, lat: 41.2995, lng: 69.2401).dhuhr,
      tosh.dhuhr,
    );
    // Noma'lum id Toshkentga qaytadi.
    expect(PrayerLocation.byId('yoq').id, 'tashkent');
  });

  group('shaharlar', () {
    test('ro‘yxat yaxlitligi', () {
      expect(kPrayerCities.first.id, 'tashkent');
      expect(kPrayerCities.map((c) => c.id).toSet(), hasLength(kPrayerCities.length));
      for (final c in kPrayerCities) {
        expect(c.lat, inInclusiveRange(37, 43), reason: c.id);
        expect(c.lng, inInclusiveRange(55, 73), reason: c.id);
      }
    });

    test('barcha shaharlarda yil davomida vaqtlar to‘g‘ri tartibda', () {
      final days = [DateTime(2026, 3, 20), DateTime(2026, 6, 21), DateTime(2026, 9, 23), DateTime(2026, 12, 21)];
      for (final c in kPrayerCities) {
        for (final d in days) {
          final r = PrayerTimesCalculator.calculate(d, lat: c.lat, lng: c.lng);
          final t = [r.fajr, r.sunrise, r.dhuhr, r.asr, r.maghrib, r.isha].map(_m).toList();
          for (var i = 1; i < t.length; i++) {
            expect(t[i], greaterThan(t[i - 1]), reason: '${c.id} ${d.month}/${d.day}: $t');
          }
        }
      }
    });

    test('sharqdagi shaharda peshin ertaroq', () {
      int dhuhr(String id) {
        final c = PrayerLocation.byId(id);
        return _m(PrayerTimesCalculator.calculate(DateTime(2026, 12, 12), lat: c.lat, lng: c.lng).dhuhr);
      }

      expect(dhuhr('andijan'), lessThan(dhuhr('samarkand')));
      expect(dhuhr('samarkand'), lessThan(dhuhr('nukus')));
    });
  });
}
