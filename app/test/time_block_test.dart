import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/timeblock/time_block_logic.dart';

// Kutilgan natijalar asl ilovadagi (block-01.js) occursRp() dan olingan.
List<String> daysOf(Map<String, dynamic> b, String from, int n) {
  final out = <String>[];
  var d = pk(from);
  for (var i = 0; i < n; i++) {
    final k = keyOf(d);
    if (occurs(b, k)) out.add(k);
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return out;
}

Map<String, dynamic> blk(String d, Map<String, dynamic> rp) =>
    {'id': 1, 'a': 1, 'd': d, 's': '09:00', 'e': '10:00', 'rp': rp, 'rep': 'rp'};

Map<String, dynamic> rp(String t, {int n = 1, List<int> wd = const [], String mo = 'num', Map<String, dynamic>? lim}) =>
    {'t': t, 'n': n, 'wd': wd, 'mo': mo, 'lim': lim ?? {'t': 'none', 'v': ''}};

void main() {
  test('hafta: Du-Cho-Ju', () {
    expect(daysOf(blk('2026-12-07', rp('week', wd: [1, 3, 5])), '2026-12-01', 21), [
      '2026-12-07', '2026-12-09', '2026-12-11', '2026-12-14', '2026-12-16', '2026-12-18', '2026-12-21',
    ]);
  });

  test('har 3 kunda', () {
    expect(daysOf(blk('2026-12-01', rp('day', n: 3)), '2026-12-01', 21), [
      '2026-12-01', '2026-12-04', '2026-12-07', '2026-12-10', '2026-12-13', '2026-12-16', '2026-12-19',
    ]);
  });

  test('har 2 haftada', () {
    expect(daysOf(blk('2026-12-07', rp('week', n: 2, wd: [1])), '2026-12-01', 21), ['2026-12-07', '2026-12-21']);
  });

  test('limit: 3 marta va sanagacha', () {
    expect(daysOf(blk('2026-12-01', rp('day', lim: {'t': 'count', 'v': 3})), '2026-12-01', 21),
        ['2026-12-01', '2026-12-02', '2026-12-03']);
    expect(daysOf(blk('2026-12-01', rp('day', lim: {'t': 'date', 'v': '2026-12-04'})), '2026-12-01', 21),
        ['2026-12-01', '2026-12-02', '2026-12-03', '2026-12-04']);
  });

  test('oy: 31-sana qisqa oylarda oxirgi kunga tushadi', () {
    final r = daysOf(blk('2026-01-31', rp('month')), '2026-01-01', 365);
    expect(r.length, 12);
    expect(r[1], '2026-02-28');
    expect(r[3], '2026-04-30');
    expect(r.last, '2026-12-31');
  });

  test('yil: 29-fevral', () {
    expect(daysOf(blk('2024-02-29', rp('year')), '2024-02-01', 1500),
        ['2024-02-29', '2025-02-28', '2026-02-28', '2027-02-28', '2028-02-29']);
  });

  test('yarim tundan oshgan blok ertasi kuni dum qismi bilan chiqadi', () {
    final data = {
      'blocks': [
        {'id': 1, 'a': 1, 'd': '2026-12-10', 's': '22:00', 'e': '06:00', 'rep': 'none'}
      ],
    };
    final d10 = daySegs(data, '2026-12-10');
    expect(d10.length, 1);
    expect(d10.first.s, 1320);
    expect(d10.first.e, 1440);
    expect(d10.first.tail, false);
    final d11 = daySegs(data, '2026-12-11');
    expect(d11.length, 1);
    expect(d11.first.tail, true);
    expect(d11.first.s, 0);
    expect(d11.first.e, 360);
  });

  test('matnlar', () {
    expect(rpLabel(rp('week', wd: [1, 2, 3, 4, 5])), 'Har hafta (Dush–Juma)');
    expect(rpLabel(rp('day', n: 3, lim: {'t': 'count', 'v': 5})), 'Har 3 kunda · 5 marta');
    expect(durText(90), '1 soat 30 daq');
    expect(durText(0), '0 daq');
  });
}
