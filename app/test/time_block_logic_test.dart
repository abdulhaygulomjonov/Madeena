import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/timeblock/time_block_logic.dart';

Map<String, dynamic> _rp(String t,
        {int n = 1, List<int> wd = const [], String mo = 'num', Map<String, dynamic>? lim}) =>
    {'t': t, 'n': n, 'wd': wd, 'mo': mo, 'lim': lim ?? {'t': 'none', 'v': ''}};

Map<String, dynamic> _blk(String d, Map<String, dynamic> rp) =>
    {'id': 1, 'a': 1, 'd': d, 's': '09:00', 'e': '10:00', 'rp': rp, 'rep': 'rp'};

void main() {
  group('sana va vaqt yordamchilari', () {
    test('p2 / keyOf / pk', () {
      expect(p2(5), '05');
      expect(p2(12), '12');
      expect(keyOf(DateTime(2026, 3, 7)), '2026-03-07');
      expect(pk('2026-12-12'), DateTime(2026, 12, 12));
      expect(keyOf(pk('2027-01-31')), '2027-01-31');
    });

    test('prevKey oy, yil va kabisa yili chegaralarida', () {
      expect(prevKey('2026-03-01'), '2026-02-28');
      expect(prevKey('2024-03-01'), '2024-02-29');
      expect(prevKey('2027-01-01'), '2026-12-31');
      expect(prevKey('2026-12-12'), '2026-12-11');
    });

    test('jsDay: yakshanba = 0, shanba = 6', () {
      expect(jsDay(DateTime(2026, 12, 13)), 0); // yakshanba
      expect(jsDay(DateTime(2026, 12, 14)), 1); // dushanba
      expect(jsDay(DateTime(2026, 12, 12)), 6); // shanba
    });

    test('m2 / hm bir-biriga teskari', () {
      expect(m2('09:30'), 570);
      expect(m2('00:00'), 0);
      expect(hm(570), '09:30');
      expect(hm(0), '00:00');
      for (final m in [0, 1, 59, 60, 61, 599, 1439]) {
        expect(m2(hm(m)), m);
      }
    });

    test('durText', () {
      expect(durText(0), '0 daq');
      expect(durText(45), '45 daq');
      expect(durText(60), '1 soat');
      expect(durText(125), '2 soat 5 daq');
    });

    test('fmtDay', () {
      expect(fmtDay('2026-12-12'), '12 dekabr 2026');
      expect(fmtDay('2027-01-05'), '5 yanvar 2027');
    });
  });

  group('xavfsiz konvertatsiya (buzilgan ma’lumotga bardoshlilik)', () {
    test('asInt', () {
      expect(asInt(7), 7);
      expect(asInt(4.9), 4);
      expect(asInt('12'), 12);
      expect(asInt('x', 3), 3);
      expect(asInt(null), 0);
      expect(asInt(null, -1), -1);
    });

    test('idStr', () {
      expect(idStr(5), '5');
      expect(idStr(5.0), '5');
      expect(idStr('abc'), 'abc');
    });

    test('hexColor noto‘g‘ri qiymatda standart rangga qaytadi', () {
      expect(hexColor('#fff'), const Color(0xFFFFFFFF));
      expect(hexColor('ff0000'), const Color(0xFFFF0000));
      expect(hexColor('#00FF00'), const Color(0xFF00FF00));
      const fallback = Color(0xFF607D8B);
      expect(hexColor('zzz'), fallback);
      expect(hexColor('12'), fallback);
      expect(hexColor(null), fallback);
    });
  });

  group('takrorlanish (occursRp)', () {
    test('har 3 kunda', () {
      final b = _blk('2026-12-01', _rp('day', n: 3));
      expect(occursRp(b, '2026-12-01'), isTrue);
      expect(occursRp(b, '2026-12-04'), isTrue);
      expect(occursRp(b, '2026-12-07'), isTrue);
      expect(occursRp(b, '2026-12-02'), isFalse);
      expect(occursRp(b, '2026-12-03'), isFalse);
    });

    test('boshlanish sanasidan oldin hech qachon takrorlanmaydi', () {
      final b = _blk('2026-12-10', _rp('day'));
      expect(occursRp(b, '2026-12-09'), isFalse);
      expect(occursRp(b, '2026-12-10'), isTrue);
    });

    test('har 2 haftada Du va Cho', () {
      final b = _blk('2026-12-07', _rp('week', n: 2, wd: [1, 3]));
      expect(occursRp(b, '2026-12-07'), isTrue);
      expect(occursRp(b, '2026-12-09'), isTrue);
      expect(occursRp(b, '2026-12-08'), isFalse); // seshanba
      expect(occursRp(b, '2026-12-14'), isFalse); // o'tkazib yuboriladigan hafta
      expect(occursRp(b, '2026-12-16'), isFalse);
      expect(occursRp(b, '2026-12-21'), isTrue);
      expect(occursRp(b, '2026-12-23'), isTrue);
    });

    test('oyda: 31-sana qisqa oyda oyning oxirgi kuniga tushadi', () {
      final b = _blk('2026-01-31', _rp('month'));
      expect(occursRp(b, '2026-02-28'), isTrue);
      expect(occursRp(b, '2026-02-27'), isFalse);
      expect(occursRp(b, '2026-03-31'), isTrue);
      expect(occursRp(b, '2026-04-30'), isTrue);
    });

    test('oyda: "oxirgi kun" rejimi', () {
      final b = _blk('2026-01-15', _rp('month', mo: 'last'));
      expect(occursRp(b, '2026-02-28'), isTrue);
      expect(occursRp(b, '2026-02-15'), isFalse);
      expect(occursRp(b, '2026-04-30'), isTrue);
    });

    test('oyda: "haftaning shu kuni" rejimi (oyning 1-dushanbasi)', () {
      final b = _blk('2026-12-07', _rp('month', mo: 'dow'));
      expect(occursRp(b, '2027-01-04'), isTrue);
      expect(occursRp(b, '2027-01-11'), isFalse);
    });

    test('yilda: 29-fevral kabisa bo‘lmagan yilda 28-fevralga tushadi', () {
      final b = _blk('2024-02-29', _rp('year'));
      expect(occursRp(b, '2025-02-28'), isTrue);
      expect(occursRp(b, '2025-03-01'), isFalse);
      expect(occursRp(b, '2028-02-29'), isTrue);
    });

    test('cheklov: soni bo‘yicha', () {
      final b = _blk('2026-12-01', _rp('day', lim: {'t': 'count', 'v': 3}));
      expect(occursRp(b, '2026-12-01'), isTrue);
      expect(occursRp(b, '2026-12-02'), isTrue);
      expect(occursRp(b, '2026-12-03'), isTrue);
      expect(occursRp(b, '2026-12-04'), isFalse);
    });

    test('cheklov: sana bo‘yicha (oxirgi kun ham kiradi)', () {
      final b = _blk('2026-12-01', _rp('day', lim: {'t': 'date', 'v': '2026-12-05'}));
      expect(occursRp(b, '2026-12-05'), isTrue);
      expect(occursRp(b, '2026-12-06'), isFalse);
    });

    test('noma’lum takrorlanish turi hech qachon takrorlanmaydi', () {
      final b = _blk('2026-12-01', _rp('bogus'));
      expect(occursRp(b, '2026-12-01'), isTrue); // boshlanish kuni
      expect(occursRp(b, '2026-12-02'), isFalse);
    });
  });

  group('takrorlanish matnlari', () {
    test('rpNm', () {
      expect(rpNm('day', 1), 'Har kuni');
      expect(rpNm('day', 3), 'Har 3 kunda');
      expect(rpNm('week', 1), 'Har hafta');
      expect(rpNm('week', 2), 'Har 2 haftada');
      expect(rpNm('month', 2), 'Har 2 oyda');
      expect(rpNm('year', 1), 'Har yil');
      expect(rpNm('bogus', 1), '');
    });

    test('limTxt', () {
      expect(limTxt(null), 'Cheklovsiz');
      expect(limTxt({'t': 'none', 'v': ''}), 'Cheklovsiz');
      expect(limTxt({'t': 'count', 'v': 5}), '5 marta');
      expect(limTxt({'t': 'date', 'v': '2026-12-31'}), 'sanagacha 2026-12-31');
    });

    test('repTxt: yangi format', () {
      expect(repTxt({'rp': _rp('day')}), ' · Har kuni');
      expect(repTxt({'rp': _rp('week', wd: [1, 2, 3, 4, 5])}), ' · Har hafta (Dush–Juma)');
      expect(repTxt({'rp': _rp('week', wd: [6, 0])}), ' · Har hafta (Shan, Yak)');
      expect(repTxt({'rp': _rp('week', n: 2)}), ' · Har 2 haftada');
      expect(repTxt({'rp': _rp('day', lim: {'t': 'count', 'v': 5})}), ' · Har kuni · 5 marta');
    });

    test('repTxt: eski format va noma’lum qiymat', () {
      expect(repTxt({'rep': 'daily'}), ' · har kuni');
      expect(repTxt({'rep': 'weekdays'}), ' · Dush–Juma');
      expect(repTxt({'rep': 'weekly'}), ' · har hafta');
      expect(repTxt({'rep': 'none'}), '');
      expect(repTxt({'rep': 'zzz'}), '');
      expect(repTxt(<String, dynamic>{}), '');
    });

    test('reminderLabel', () {
      expect(reminderLabel(-1), 'Eslatmasiz');
      expect(reminderLabel(0), 'Aynan vaqtida');
      expect(reminderLabel(5), '5 daqiqa oldin');
      expect(reminderLabel(1440), '1 kun oldin');
      expect(reminderLabel(7), '7 daqiqa oldin'); // ro'yxatda yo'q: umumiy matn
    });
  });
}
