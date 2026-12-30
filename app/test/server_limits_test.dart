import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/crash_reporter.dart';

/// Ilova va `firestore.rules` chegaralari bir-biridan ajralib ketmasin.
void main() {
  final rules = File('firestore.rules').readAsStringSync();

  test('xato hisoboti ID si: UTC kun raqami va o’rin', () {
    expect(CrashReporter.docId(DateTime.utc(1970, 1, 2, 23), 7), '1_7');
    expect(CrashReporter.dailySlots, 200);
    expect(rules, contains('validCrashId'));
  });
}
