import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/crash_reporter.dart';
import 'package:madeena_app/features/profile/xp_engine.dart';

/// Ilova va `firestore.rules` chegaralari bir-biridan ajralib ketmasin.
void main() {
  final rules = File('firestore.rules').readAsStringSync();

  test('reyting chegaralari qoidalar bilan bir xil', () {
    for (final max in [kLbMaxDayXp, kLbMaxWeekXp, kLbMaxMonthXp]) {
      expect(rules, contains(', $max)'));
    }
    for (var i = 1; i < kXpLevels.length; i++) {
      expect(rules, contains('xp >= ${kXpLevels[i].from} ? $i'));
    }
  });

  test('davr qiymatlari chegaradan oshmaydi', () {
    final now = DateTime(2026, 12, 13, 20);
    final s = XpEngine.compute(
      sessions: [
        {'t': now.millisecondsSinceEpoch, 'm': 100000},
      ],
      cancels: const [],
      now: now,
    );
    expect(s.perMap(), {
      'd20261213': kLbMaxDayXp,
      'w20261207': kLbMaxWeekXp,
      'm202612': kLbMaxMonthXp,
    });
  });

  test('xato hisoboti ID si: UTC kun raqami va o’rin', () {
    expect(CrashReporter.docId(DateTime.utc(1970, 1, 2, 23), 7), '1_7');
    expect(CrashReporter.dailySlots, 200);
    expect(rules, contains('validCrashId'));
  });
}
