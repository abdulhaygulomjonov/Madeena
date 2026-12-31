import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/crash_reporter.dart';

void main() {
  Object formatError() {
    try {
      jsonDecode('{"maxfiy_yozuv": yoq}');
    } on FormatException catch (e) {
      return e;
    }
    throw StateError('FormatException kutilgan edi');
  }

  test('JSON xatosida foydalanuvchi ma\'lumoti ketmaydi', () {
    final out = CrashReporter.describe(formatError(), null);
    expect(out, startsWith('FormatException:'));
    expect(out, isNot(contains('maxfiy_yozuv')));
  });

  test('o\'ralgan FormatException ham tozalanadi', () {
    final out = CrashReporter.describe(Exception('yuklash: ${formatError()}'), null);
    expect(out, isNot(contains('maxfiy_yozuv')));
  });

  test('email va so\'rov parametrlari yashiriladi', () {
    final out = CrashReporter.describe(
      Exception('ali@example.com https://x.uz/a?token=sir123'),
      null,
    );
    expect(out, contains('<email>'));
    expect(out, isNot(contains('example.com')));
    expect(out, isNot(contains('sir123')));
  });

  test('uzun matn qisqartiriladi', () {
    expect(CrashReporter.describe('x' * 5000, null), hasLength(1400));
  });
}
