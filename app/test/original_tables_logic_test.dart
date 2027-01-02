import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/storage/original_import.dart';
import 'package:madeena_app/features/tables/original_common.dart';
import 'package:madeena_app/features/tables/original_text.dart';

/// Jadvallar mantig'i (formula, sana, CSV, import): Flutter vidjetlarisiz.
double _eval(String fx, [Map<String, double> vars = const {}]) => fxParse(fx)((n) => vars[n] ?? 0);

Map<String, dynamic> _table() => {
      'cols': [
        {'id': 1, 'n': 'Narx', 't': 'amount'},
        {'id': 2, 'n': 'Soni', 't': 'amount'},
        {'id': 3, 'n': 'Jami', 't': 'formula', 'fx': '[Narx]*[Soni]'},
        {'id': 4, 'n': 'Chek', 't': 'check'},
        {'id': 5, 'n': 'Jami+1', 't': 'formula', 'fx': '[Jami]+1'},
      ],
    };

void main() {
  group('fxParse: amallar va ustuvorlik', () {
    test('+ - * / % ustuvorligi va qavslar', () {
      expect(_eval('1+2*3'), 7);
      expect(_eval('(1+2)*3'), 9);
      expect(_eval('7 - 2 - 1'), 4, reason: 'chapdan o‘ngga');
      expect(_eval('10/4'), 2.5);
      expect(_eval('10%4'), 2);
    });

    test('daraja o‘ngdan chapga, minus darajadan keyin', () {
      expect(_eval('2^3^2'), 512);
      expect(_eval('-2^2'), -4);
      expect(_eval('+5'), 5);
      expect(_eval('--3'), 3);
    });

    test('funksiyalar (katta-kichik harf farqsiz)', () {
      expect(_eval('SUM(1,2,3)'), 6);
      expect(_eval('avg(2,4)'), 3);
      expect(_eval('MIN(3,1,2)'), 1);
      expect(_eval('MAX(3,1,2)'), 3);
      expect(_eval('ABS(-5)'), 5);
      expect(_eval('ROUND(2.567,2)'), 2.57);
      expect(_eval('ROUND(2.5)'), 3);
      expect(_eval('SUM()'), 0);
    });

    test('ustun havolalari qiymat bilan almashtiriladi va refs ga yig‘iladi', () {
      final refs = <String>[];
      final f = fxParse('[Narx]*[Soni]', refs);
      expect(refs, ['Narx', 'Soni']);
      expect(f((n) => n == 'Narx' ? 1500 : 3), 4500);
    });

    test('noto‘g‘ri formula FormatException beradi', () {
      for (final bad in ['1+', '(1+2', '1 2', 'FOO(1)', '2 \$ 3', '[abc', '', 'SUM(1 2)']) {
        expect(() => fxParse(bad), throwsFormatException, reason: '"$bad"');
      }
    });
  });

  group('fxValue', () {
    test('ustun nomlari bo‘yicha qator qiymatlaridan hisoblaydi (satr ham son bo‘ladi)', () {
      final row = {'v': {'1': '1500', '2': 3}};
      final jami = (_table()['cols'] as List)[2] as Map;
      expect(fxValue(_table(), row, jami), 4500);
    });

    test('formula boshqa formulaga tayanishi mumkin', () {
      final row = {'v': {'1': 10, '2': 2}};
      final c = (_table()['cols'] as List)[4] as Map;
      expect(fxValue(_table(), row, c), 21);
    });

    test('belgi (check) ustuni 1/0 bo‘ladi, noma‘lum ustun va bo‘sh katak 0', () {
      final t = _table();
      final f = {'id': 9, 'n': 'F', 't': 'formula', 'fx': '[Chek]*10+[Yo‘q]+[Narx]'};
      expect(fxValue(t, {'v': {'4': 1}}, f), 10);
      expect(fxValue(t, {'v': {'4': 0, '1': 5}}, f), 5);
    });

    test('noto‘g‘ri formula, nolga bo‘lish va cheksiz rekursiya null/chekli qaytaradi', () {
      final t = {
        'cols': [
          {'id': 1, 'n': 'A', 't': 'formula', 'fx': '[A]+1'},
        ],
      };
      final row = {'v': <String, dynamic>{}};
      expect(fxValue(t, row, {'id': 2, 'n': 'X', 't': 'formula', 'fx': '1+'}), isNull);
      expect(fxValue(t, row, {'id': 2, 'n': 'X', 't': 'formula', 'fx': '1/0'}), isNull);
      expect(fxValue(t, row, {'id': 2, 'n': 'X', 't': 'formula'}), isNull);
      final self = fxValue(t, row, (t['cols'] as List).first as Map);
      expect(self, isNotNull);
      expect(self!.isFinite, isTrue);
    });
  });

  group('parseDate', () {
    test('qo‘llab-quvvatlanadigan formatlar', () {
      expect(parseDate('2026-12-06'), '2026-12-06');
      expect(parseDate('2026-1-5'), '2026-01-05');
      expect(parseDate(' 2026-12-06 '), '2026-12-06');
      expect(parseDate('12/25/2026'), '2026-12-25');
      expect(parseDate('25/12/2026'), '2026-12-25', reason: 'oy 12 dan katta bo‘lsa o‘rni almashadi');
      expect(parseDate('5/3/26'), '2026-05-03');
      expect(parseDate('25.12.2026'), '2026-12-25');
      expect(parseDate('25-12-26'), '2026-12-25');
    });

    test('mavjud bo‘lmagan sana va ma‘nosiz matn null', () {
      expect(parseDate('2026-02-30'), isNull);
      expect(parseDate('31/04/2026'), isNull);
      expect(parseDate('abc'), isNull);
      expect(parseDate(''), isNull);
    });
  });

  group('convertText (joylash)', () {
    test('belgi', () {
      for (final yes in ['1', 'true', 'X', '✓', 'Ha', '+', ' ok ']) {
        expect(convertText({'t': 'check'}, yes), 1, reason: yes);
      }
      expect(convertText({'t': 'check'}, 'yo‘q'), isNull);
      expect(convertText({'t': 'check'}, ''), isNull);
    });

    test('summa: bo‘shliq, vergul va nuqta variantlari', () {
      final c = {'t': 'amount'};
      expect(convertText(c, '1 500'), 1500);
      expect(convertText(c, '1\u00A0500'), 1500);
      expect(convertText(c, '1,5'), 1.5);
      expect(convertText(c, '1,234.5'), 1234.5);
      expect(convertText(c, 'abc'), isNull);
    });

    test('sana va matn', () {
      expect(convertText({'t': 'date'}, '5/3/26'), '2026-05-03');
      expect(convertText({'t': 'text'}, ''), isNull);
      expect(convertText({'t': 'text'}, 'salom'), 'salom');
    });
  });

  group('CSV / TSV', () {
    test('quoteCell: ajratgich, qo‘shtirnoq va yangi qatorni o‘raydi', () {
      expect(quoteCell('oddiy', ','), 'oddiy');
      expect(quoteCell('a,b', ','), '"a,b"');
      expect(quoteCell('u "dedi"', ','), '"u ""dedi"""');
      expect(quoteCell('a\nb', ','), '"a\nb"');
      expect(quoteCell('a\tb', '\t'), '"a\tb"');
      expect(quoteCell('a,b', '\t'), 'a,b');
    });

    test('parseDelimited: oddiy, qo‘shtirnoqli, CRLF, BOM, bo‘sh maydon', () {
      expect(parseDelimited('a,b\n1,2', ','), [['a', 'b'], ['1', '2']]);
      expect(parseDelimited('x,"a,b"\n"l1\nl2",y', ','), [['x', 'a,b'], ['l1\nl2', 'y']]);
      expect(parseDelimited('a,b\r\n1,2\r\n', ','), [['a', 'b'], ['1', '2']]);
      expect(parseDelimited('\uFEFFa,b', ','), [['a', 'b']]);
      expect(parseDelimited('"a ""b"" c",d', ','), [['a "b" c', 'd']]);
      expect(parseDelimited('a,,c', ','), [['a', '', 'c']]);
      expect(parseDelimited('a\tb\n1\t2', '\t'), [['a', 'b'], ['1', '2']]);
      expect(parseDelimited('', ','), isEmpty);
    });

    test('tableCsv: sarlavha, formula natijasi, rasm ustuni bo‘sh, vergulli qiymat o‘raladi', () {
      final t = {
        'cols': [
          {'id': 1, 'n': 'Narx', 't': 'amount'},
          {'id': 2, 'n': 'Izoh, qisqa', 't': 'text'},
          {'id': 3, 'n': 'Rasm', 't': 'image'},
          {'id': 4, 'n': 'Ikki', 't': 'formula', 'fx': '[Narx]*2'},
        ],
        'rows': [
          {'id': 1, 'v': {'1': 5, '2': 'a,b'}},
          {'id': 2, 'v': <String, dynamic>{}},
        ],
      };
      expect(tableCsv(t), 'Narx,"Izoh, qisqa",Rasm,Ikki\n5,"a,b",,10\n,,,0');
    });

    test('tableCsv -> tableFromCsv aylanma yo‘li qiymatlarni saqlaydi', () {
      final csv = 'Nom,Narx\n"Olma, qizil",1500\nNon,2500.5';
      final t = tableFromCsv('Bozor', csv, []);
      expect(tableCsv(t), csv);
    });

    test('tableFromCsv: turlar aniqlanadi, bo‘sh qator tashlanadi, bo‘sh sarlavha nomlanadi', () {
      final t = tableFromCsv('Import', 'Nom,,Sana,Aralash\nOlma,1500,2026-01-02,1\nNon,2500.5,2026-01-03,x\n,,,\n', ['t1']);
      expect(t['n'], 'Import');
      expect(t['tags'], ['t1']);
      final cols = (t['cols'] as List).cast<Map>();
      expect(cols.map((c) => c['n']), ['Nom', 'Ustun 2', 'Sana', 'Aralash']);
      expect(cols.map((c) => c['t']), ['text', 'amount', 'date', 'text']);
      expect(cols.map((c) => c['w']), [colWidths['text'], colWidths['amount'], colWidths['date'], colWidths['text']]);
      expect(cols.map((c) => c['id']).toSet(), hasLength(4));

      final rows = (t['rows'] as List).cast<Map>();
      expect(rows, hasLength(2));
      expect(rows[0]['v']['${cols[1]['id']}'], 1500);
      expect(rows[1]['v']['${cols[1]['id']}'], 2500.5);
      expect(rows[0]['v']['${cols[2]['id']}'], '2026-01-02');
      expect(t['cfg'], {'sum': true, 'rh': 'n'});
    });

    test('bo‘sh CSV FormatException beradi', () {
      expect(() => tableFromCsv('X', '', []), throwsFormatException);
    });
  });

  group('umumiy yordamchilar', () {
    test('hexColor / toHex', () {
      expect(hexColor('#ff8800'), const Color(0xFFFF8800));
      expect(hexColor('#FF8800'), const Color(0xFFFF8800));
      for (final bad in <dynamic>['ff8800', '#fff', '#gggggg', null, 123]) {
        expect(hexColor(bad), isNull, reason: '$bad');
      }
      expect(toHex(const Color(0xFFFF8800)), '#ff8800');
      expect(toHex(hexColor('#0a0b0c')!), '#0a0b0c');
    });

    test('textOn: oqarish fonda qora matn, to‘q fonda och matn', () {
      expect(textOn(const Color(0xFFFFFFFF)), const Color(0xFF111111));
      expect(textOn(const Color(0xFFFFFF00)), const Color(0xFF111111));
      expect(textOn(const Color(0xFF000000)), const Color(0xFFFFF9F0));
      expect(textOn(const Color(0xFF455A64)), const Color(0xFFFFF9F0));
    });

    test('sana formatlari', () {
      expect(isoDate(DateTime(2026, 3, 5)), '2026-03-05');
      expect(shortDate('2026-12-06'), '12/6/26');
      expect(shortDate('abc'), 'abc');
      expect(shortDate('26-12-06'), '26-12-06');
    });

    test('fmtNum: 3 xonagacha yaxlitlaydi, yaroqsizga bo‘sh matn', () {
      expect(fmtNum(1500), '1500');
      expect(fmtNum(2.5), '2.5');
      expect(fmtNum('3.14159'), '3.142');
      expect(fmtNum(-2), '-2');
      expect(fmtNum(0.0004), '0');
      expect(fmtNum(null), '');
      expect(fmtNum('abc'), '');
      expect(fmtNum(double.infinity), '');
    });

    test('tbGroupKey: nom boshidagi raqam', () {
      expect(tbGroupKey('10 Oylik'), '10');
      expect(tbGroupKey('  2x'), '2');
      expect(tbGroupKey('Budjet'), '');
      expect(tbGroupKey('Yil 2026'), '');
    });

    test('newId qat’iy o‘sadi, blankRow bo‘sh qator beradi', () {
      final a = newId(), b = newId(), c = newId();
      expect(b, greaterThan(a));
      expect(c, greaterThan(b));
      final r = blankRow({});
      expect(r['v'], isEmpty);
      expect(r['id'], isA<int>());
    });

    test('colByName: bo‘shliq va harf registriga befarq', () {
      final t = _table();
      expect(colByName(t, '  narx ')!['id'], 1);
      expect(colByName(t, 'Yo‘q'), isNull);
    });
  });

  group('zaxira fayli (parseBackup, BackupStats)', () {
    Uint8List bytes(Object o) => Uint8List.fromList(utf8.encode(jsonEncode(o)));

    test('yaroqsiz tuzilma FormatException beradi', () {
      expect(() => parseBackup(bytes([1, 2])), throwsFormatException);
      expect(() => parseBackup(bytes({'data': {}})), throwsFormatException);
      expect(() => parseBackup(bytes({'data': {'tb': {'tables': 'x'}}})), throwsFormatException);
      expect(() => parseBackup(Uint8List.fromList(utf8.encode('{buzuq'))), throwsFormatException);
    });

    test('yaroqli zaxira qaytariladi', () {
      final env = parseBackup(bytes({'data': {'tb': {'tables': []}}}));
      expect(((env['data'] as Map)['tb'] as Map)['tables'], isEmpty);
    });

    test('BackupStats: qator, ustun, to‘la katak, belgi va rang sanaladi', () {
      final env = {
        'data': {
          'tb': {
            'tables': [
              {
                'n': 'A',
                'cols': [
                  {'id': 1, 't': 'text'},
                  {'id': 2, 't': 'check'},
                ],
                'rows': [
                  {'v': {'1': 'x', '2': 1}, 'bg': {'1': '#fff'}},
                  {'v': {'1': '', '2': 0}},
                ],
              },
              {'n': 'B', 'cols': [], 'rows': []},
            ],
          },
        },
      };
      final s = BackupStats(env);
      expect(s.tables, 2);
      expect(s.rows, 2);
      expect(s.cols, 2);
      expect(s.filled, 2, reason: '"x" va 1; bo‘sh matn va 0 hisobga olinmaydi');
      expect(s.checked, 1);
      expect(s.colored, 1);
      expect(s.text(), startsWith('JAMI: 2 jadval, 2 qator, 2 ustun, 2 to\'la, 1 belgi, 1 rangli'));
      expect(s.text(), contains('A: 2 qator, 2 ustun, 2 to\'la, 1 belgi, 1 rangli'));
    });
  });
}
