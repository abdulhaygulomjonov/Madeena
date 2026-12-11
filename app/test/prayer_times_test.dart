import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/utils/prayer_times.dart';

void main() {
  test('Tashkent 11 Dec 2026 is close to the Sajda reference table', () {
    final r = PrayerTimesCalculator.calculate(DateTime(2026, 12, 11));
    int m(String s) => int.parse(s.substring(0, 2)) * 60 + int.parse(s.substring(3));
    // Sajda: 06:16, 07:38, 12:16, 15:13, 16:59, 18:17 (±1 daqiqa)
    expect((m(r.fajr) - m('06:16')).abs(), lessThanOrEqualTo(1));
    expect((m(r.sunrise) - m('07:38')).abs(), lessThanOrEqualTo(1));
    expect((m(r.dhuhr) - m('12:16')).abs(), lessThanOrEqualTo(1));
    expect((m(r.asr) - m('15:13')).abs(), lessThanOrEqualTo(1));
    expect((m(r.maghrib) - m('16:59')).abs(), lessThanOrEqualTo(1));
    expect((m(r.isha) - m('18:17')).abs(), lessThanOrEqualTo(1));
  });
}
