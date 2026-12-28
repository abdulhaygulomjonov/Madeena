import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/app_log.dart';

class _BadToString {
  @override
  String toString() => throw StateError('toString yiqildi');
}

void main() {
  setUp(AppLog.clear);

  test('xato yozib qo‘yiladi va [where] belgisi bilan chiqadi', () {
    AppLog.error(StateError('sinov'), StackTrace.current, 'sync');
    expect(AppLog.recent, hasLength(1));
    expect(AppLog.recent.single, contains('[sync]'));
    expect(AppLog.recent.single, contains('sinov'));
  });

  test('faqat oxirgi maxEntries ta yozuv saqlanadi (eng eskisi o‘chadi)', () {
    for (var i = 0; i < AppLog.maxEntries + 10; i++) {
      AppLog.error('e$i');
    }
    expect(AppLog.recent, hasLength(AppLog.maxEntries));
    expect(AppLog.recent.first, endsWith('e10'));
    expect(AppLog.recent.last, endsWith('e${AppLog.maxEntries + 9}'));
  });

  test('toString() yiqiladigan obyekt bilan ham hech qachon xato bermaydi', () {
    expect(() => AppLog.error(_BadToString()), returnsNormally);
  });

  test('recent ro‘yxatini tashqaridan o‘zgartirib bo‘lmaydi', () {
    AppLog.error('x');
    expect(() => AppLog.recent.add('y'), throwsUnsupportedError);
    expect(AppLog.recent, hasLength(1));
  });

  test('clear() ro‘yxatni bo‘shatadi', () {
    AppLog.error('x');
    AppLog.clear();
    expect(AppLog.recent, isEmpty);
  });
}
