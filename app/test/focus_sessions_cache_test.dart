import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/focus/focus_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('seanslar keshi: jami, kunlik daqiqa va seriya to‘g‘ri hisoblanadi', () async {
    final now = DateTime.now();
    int at(int daysAgo) => DateTime(now.year, now.month, now.day - daysAgo, 12).millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'nd-v1': jsonEncode({
        'ses': [
          {'t': at(0), 'm': 25, 's': 0},
          {'t': at(0), 'm': 10, 's': 1},
          {'t': at(1), 'm': 30, 's': 2},
          {'t': at(3), 'm': 5, 's': 3},
        ],
      }),
    });
    final sp = await SharedPreferences.getInstance();
    final f = FocusStore(PrefsStore(sp));

    expect(f.sessions.length, 4);
    expect(identical(f.sessions, f.sessions), isTrue); // qayta hisoblanmaydi
    expect(f.totalMinutes, 70);
    expect(f.todayMinutes, 35);
    expect(f.minutesOn(DateTime(now.year, now.month, now.day - 1, 12)), 30);
    expect(f.minutesOn(DateTime(now.year, now.month, now.day - 2, 12)), 0);
    expect(f.streak, 2);
    f.dispose();
  });
}
