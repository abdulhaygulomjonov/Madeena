import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/utils/hijri_date.dart';

void _expectH(HijriDate h, int y, int m, int d) {
  expect((h.year, h.month, h.day), (y, m, d));
}

void main() {
  group('jadval ichidagi sanalar', () {
    test('Rajab 1448 boshi', () {
      _expectH(HijriDate.fromGregorian(DateTime(2026, 12, 10)), 1448, 7, 1);
      _expectH(HijriDate.fromGregorian(DateTime(2026, 12, 12)), 1448, 7, 3);
    });

    test('vaqt qismi (soat/daqiqa) natijaga ta’sir qilmaydi', () {
      _expectH(HijriDate.fromGregorian(DateTime(2026, 12, 10, 23, 59, 59)), 1448, 7, 1);
      _expectH(HijriDate.fromGregorian(DateTime(2026, 12, 10, 0, 0, 1)), 1448, 7, 1);
    });

    test('Ramazon 1448 boshi va oxiri', () {
      _expectH(HijriDate.fromGregorian(DateTime(2027, 2, 8)), 1448, 9, 1);
      _expectH(HijriDate.fromGregorian(DateTime(2027, 3, 9)), 1448, 9, 30);
      _expectH(HijriDate.fromGregorian(DateTime(2027, 3, 10)), 1448, 10, 1);
    });

    test('yil almashishi: Zulhijja 1448 → Muharram 1449', () {
      _expectH(HijriDate.fromGregorian(DateTime(2027, 6, 5)), 1448, 12, 29);
      _expectH(HijriDate.fromGregorian(DateTime(2027, 6, 6)), 1449, 1, 1);
    });

    test('jadvalning har bir kuni oldingisidan aynan 1 kun keyin yoki yangi oy boshi', () {
      var prev = HijriDate.fromGregorian(DateTime(2026, 12, 10));
      for (var i = 1; i < 354; i++) {
        final h = HijriDate.fromGregorian(DateTime(2026, 12, 10 + i));
        final sameMonth = h.year == prev.year && h.month == prev.month && h.day == prev.day + 1;
        final nextMonth = h.day == 1 &&
            ((h.year == prev.year && h.month == prev.month + 1) || (h.year == prev.year + 1 && prev.month == 12 && h.month == 1));
        expect(sameMonth || nextMonth, isTrue, reason: 'kun $i: ${prev.formatUz()} -> ${h.formatUz()}');
        expect(h.day, inInclusiveRange(1, 30));
        prev = h;
      }
    });
  });

  group('oy uzunligi va oy boshi', () {
    test('monthStart jadvaldan', () {
      expect(HijriDate.monthStart(1448, 7), DateTime(2026, 12, 10));
      expect(HijriDate.monthStart(1448, 9), DateTime(2027, 2, 8));
      expect(HijriDate.monthStart(1449, 1), DateTime(2027, 6, 6));
    });

    test('monthLength 29 yoki 30', () {
      expect(HijriDate.monthLength(1448, 7), 30);
      expect(HijriDate.monthLength(1448, 10), 29);
      expect(HijriDate.monthLength(1448, 12), 29); // yil chegarasi
      expect(HijriDate.monthLength(1449, 6), 29);
    });

    test('monthStart → fromGregorian aylanma yo‘li oyning 1-kunini beradi', () {
      final months = [
        for (var m = 7; m <= 12; m++) (1448, m),
        for (var m = 1; m <= 6; m++) (1449, m),
      ];
      for (final (y, m) in months) {
        final g = HijriDate.monthStart(y, m);
        _expectH(HijriDate.fromGregorian(g), y, m, 1);
        // Oldingi kun — oldingi oyda.
        final before = HijriDate.fromGregorian(DateTime(g.year, g.month, g.day - 1));
        expect(before.month == m && before.year == y, isFalse, reason: '$y/$m');
      }
    });
  });

  group('jadvaldan tashqari (arifmetik) sanalar', () {
    test('jadvaldan oldin: mantiqiy oraliq va davomiylik', () {
      final h = HijriDate.fromGregorian(DateTime(2026, 6, 1));
      expect(h.year, 1447);
      expect(h.month, 12);
      expect(h.day, inInclusiveRange(1, 30));
    });

    test('jadval chegarasidan bir kun oldin: oldingi oyning oxiri', () {
      final h = HijriDate.fromGregorian(DateTime(2026, 12, 9));
      expect((h.year, h.month), (1448, 6));
      expect(h.day, greaterThanOrEqualTo(28));
    });

    test('jadvaldan keyin ham xato bermaydi, kunlar 1..30 oralig‘ida', () {
      for (var i = 0; i < 400; i += 7) {
        final h = HijriDate.fromGregorian(DateTime(2027, 12, 1 + i));
        expect(h.year, greaterThanOrEqualTo(1449));
        expect(h.month, inInclusiveRange(1, 12));
        expect(h.day, inInclusiveRange(1, 30));
      }
    });
  });

  group('nomlar va format', () {
    test('formatUz', () {
      expect(const HijriDate(1448, 7, 3).formatUz(), '3-Rajab, 1448 h.');
      expect(const HijriDate(1448, 9, 1).formatUz(), '1-Ramazon, 1448 h.');
    });

    test('monthName chegaradan chiqsa ham xato bermaydi', () {
      expect(HijriDate.monthName(0), 'Muharram');
      expect(HijriDate.monthName(1), 'Muharram');
      expect(HijriDate.monthName(12), 'Zulhijja');
      expect(HijriDate.monthName(99), 'Zulhijja');
      expect(HijriDate.monthNamesUz, hasLength(12));
    });
  });
}
