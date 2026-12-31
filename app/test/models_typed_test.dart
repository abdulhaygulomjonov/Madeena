import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/models/date_item.dart';
import 'package:madeena_app/core/models/legacy_task.dart';

void main() {
  group('DateItem', () {
    test('fromMap → toMap saqlash formatini o‘zgartirmaydi', () {
      final m = {'id': 7, 't': 'Ramazon', 'd': '2027-02-08', 'rd': 3, 'rt': '08:30'};
      expect(DateItem.fromMap(m).toMap(), m);
    });

    test('eslatmasiz yozuvda rd va rt yo‘q', () {
      final m = {'id': 7, 't': 'A', 'd': '2027-02-08'};
      expect(DateItem.fromMap(m).toMap(), m);
    });

    test('noto‘g‘ri turdagi maydonlar yiqitmaydi', () {
      final d = DateItem.fromMap({'id': 'x', 'rd': 'uch'});
      expect(d.id, 0);
      expect(d.rawId, 'x');
      expect(d.remindDays, isNull);
      expect(d.title, '');
    });

    test('listFrom Map bo‘lmaganlarni tashlaydi', () {
      expect(DateItem.listFrom(['a', 1, null, {'id': 1}]), hasLength(1));
      expect(DateItem.listFrom(null), isEmpty);
      expect(DateItem.listFrom('matn'), isEmpty);
    });

    test('calendarKey nollarni olib tashlaydi, yaroqsizda null', () {
      expect(DateItem.fromMap({'d': '2027-03-05'}).calendarKey, '2027-3-5');
      expect(DateItem.fromMap({'d': '2027-03'}).calendarKey, isNull);
      expect(DateItem.fromMap({'d': 'a-b-c'}).calendarKey, isNull);
    });

    test('reminderAt: kun ayiriladi, vaqt standart 09:00', () {
      expect(DateItem.fromMap({'d': '2027-03-10', 'rd': 3}).reminderAt, DateTime(2027, 3, 7, 9));
      expect(DateItem.fromMap({'d': '2027-03-10', 'rd': 0, 'rt': '18:45'}).reminderAt, DateTime(2027, 3, 10, 18, 45));
      expect(DateItem.fromMap({'d': '2027-03-10'}).reminderAt, isNull);
      expect(DateItem.fromMap({'d': 'xato', 'rd': 1}).reminderAt, isNull);
    });
  });

  group('LegacyTask', () {
    test('to‘liq yozuv', () {
      final t = LegacyTask.fromRaw({'t': ' Kitob ', 'g': [2], 's': '7:05', 'd': '2027-01-02', 'x': true})!;
      expect(t.title, 'Kitob');
      expect(t.section, 'asr');
      expect(t.time, '7:05');
      expect(t.date, '2027-01-02');
      expect(t.done, isTrue);
    });

    test('yaroqsiz qiymatlar standartga tushadi', () {
      final t = LegacyTask.fromRaw({'t': 'A', 'g': ['x'], 's': 'tong', 'd': '2027', 'x': 1})!;
      expect(t.section, 'before_fajr');
      expect(t.time, '');
      expect(t.date, '');
      expect(t.done, isFalse);
    });

    test('nomsiz yoki Map bo‘lmagan yozuv null', () {
      expect(LegacyTask.fromRaw({'t': '  '}), isNull);
      expect(LegacyTask.fromRaw('A'), isNull);
    });
  });
}
