import 'package:flutter/material.dart';
import 'time_block_consts.dart';

/// Asl ilovadagi (`block-01.js`) faoliyat / blok / takrorlash mantig'ining
/// aynan ko'chirmasi. Ma'lumot formati o'zgarmagan: `data['acts']`,
/// `data['blocks']`, `data['bdone']` — zaxira nusxa va Drive bilan mos.

const List<String> kUzMonthsLower = [
  'yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun',
  'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'
];

/// JS `getDay()` tartibida: 0 = yakshanba.
const List<String> kWeekShort = ['Yak', 'Du', 'Se', 'Chor', 'Pay', 'Ju', 'Shan'];

/// Takrorlash oynasidagi hafta kunlari tartibi (Dushanba birinchi).
const List<int> kRpWeekOrder = [1, 2, 3, 4, 5, 6, 0];

/// Eslatma variantlari (RMO).
const List<(int, String)> kReminderOpts = [
  (-1, 'Eslatmasiz'),
  (0, 'Aynan vaqtida'),
  (5, '5 daqiqa oldin'),
  (10, '10 daqiqa oldin'),
  (30, '30 daqiqa oldin'),
  (60, '1 soat oldin'),
  (120, '2 soat oldin'),
  (1440, '1 kun oldin'),
];

String p2(int n) => n.toString().padLeft(2, '0');
String keyOf(DateTime d) => '${d.year}-${p2(d.month)}-${p2(d.day)}';
DateTime pk(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

int jsDay(DateTime d) => d.weekday % 7;
String todayKey() => keyOf(DateTime.now());
String prevKey(String k) {
  final d = pk(k);
  return keyOf(DateTime(d.year, d.month, d.day - 1));
}

String fmtDay(String k) {
  final d = pk(k);
  return '${d.day} ${kUzMonthsLower[d.month - 1]} ${d.year}';
}

int m2(String t) {
  final a = t.split(':');
  return int.parse(a[0]) * 60 + int.parse(a[1]);
}

String hm(int m) => '${p2(m ~/ 60)}:${p2(m % 60)}';

String durText(int m) {
  final h = m ~/ 60, r = m % 60;
  final s = '${h > 0 ? '$h soat' : ''}${h > 0 && r > 0 ? ' ' : ''}${r > 0 ? '$r daq' : ''}';
  return s.isEmpty ? '0 daq' : s;
}

String idStr(dynamic id) {
  if (id is num && id == id.truncate()) return id.toInt().toString();
  return '$id';
}

int asInt(dynamic v, [int def = 0]) {
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? def;
}

Color hexColor(dynamic c) {
  var s = '$c'.replaceAll('#', '').trim();
  if (s.length == 3) s = s.split('').map((e) => '$e$e').join();
  if (s.length != 6) return const Color(0xFF607D8B);
  final v = int.tryParse(s, radix: 16);
  return v == null ? const Color(0xFF607D8B) : Color(0xFF000000 | v);
}

bool isEmojiSticker(String i) => i.codeUnits.any((u) => u > 127);

// ---------------------------------------------------------------------------
// Faoliyatlar
// ---------------------------------------------------------------------------

Map<String, dynamic> actOf(Map<String, dynamic> data, dynamic id) {
  for (final a in (data['acts'] as List? ?? const [])) {
    if (a is Map && a['id'] == id) return Map<String, dynamic>.from(a);
  }
  return {'id': 0, 'n': 'Noma’lum', 'i': 'dot', 'c': '#607d8b'};
}

int _uidCounter = 0;
int newUid() {
  if (_uidCounter == 0) _uidCounter = DateTime.now().millisecondsSinceEpoch;
  return ++_uidCounter;
}

/// Asl `migrate()`: faoliyatlar bo'sh bo'lsa 6 ta standart faoliyat qo'shiladi.
/// Faqat `acts` bo'sh bo'lganda ishlaydi — mavjud ma'lumotga tegmaydi.
bool seedDefaultActs(Map<String, dynamic> data) {
  final acts = (data['acts'] as List?) ?? <dynamic>[];
  if (acts.isNotEmpty) return false;
  const seed = [
    ['Uyqu', 'moon', 0],
    ['Dars', 'book', 4],
    ['IELTS', 'head', 1],
    ['Ovqat', 'food', 2],
    ['Sport', 'gym', 7],
    ['Ibodat', 'star', 6],
  ];
  data['acts'] = [
    for (final x in seed) {'id': newUid(), 'n': x[0], 'i': x[1], 'c': kTbDefaultCols[x[2] as int]},
  ];
  return true;
}

// ---------------------------------------------------------------------------
// Takrorlash (rp)
// ---------------------------------------------------------------------------

DateTime _wkStart(DateTime d) => DateTime(d.year, d.month, d.day - ((jsDay(d) + 6) % 7));

int _dayDiff(DateTime a, DateTime b) =>
    (DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inHours / 24).round();

int _dimN(int y, int month1) => DateTime(y, month1 + 1, 0).day;

List<int> _rpWd(Map r) => [for (final x in (r['wd'] as List? ?? const [])) asInt(x)];

bool rpHit(Map r, DateTime s, DateTime d) {
  final n = asInt(r['n'], 1) < 1 ? 1 : asInt(r['n'], 1);
  final t = r['t'];
  if (t == 'day') return _dayDiff(s, d) % n == 0;
  if (t == 'week') {
    final wk = _dayDiff(_wkStart(s), _wkStart(d)) ~/ 7;
    if (wk % n != 0) return false;
    final wl = _rpWd(r);
    final wd = wl.isNotEmpty ? wl : [jsDay(s)];
    return wd.contains(jsDay(d));
  }
  if (t == 'month') {
    final mm = (d.year - s.year) * 12 + d.month - s.month;
    if (mm < 0 || mm % n != 0) return false;
    final dm = _dimN(d.year, d.month);
    if (r['mo'] == 'last') return d.day == dm;
    if (r['mo'] == 'dow') {
      if (jsDay(d) != jsDay(s)) return false;
      final o = (s.day / 7).ceil();
      if (o >= 5) return d.day + 7 > dm;
      return (d.day / 7).ceil() == o;
    }
    return d.day == (s.day < dm ? s.day : dm);
  }
  if (t == 'year') {
    final yy = d.year - s.year;
    if (yy < 0 || yy % n != 0 || d.month != s.month) return false;
    final dm = _dimN(d.year, s.month);
    return d.day == (s.day < dm ? s.day : dm);
  }
  return false;
}

bool occursRp(Map b, String k) {
  final r = b['rp'] as Map;
  final bd = '${b['d']}';
  if (k.compareTo(bd) < 0) return false;
  if (k == bd) return true;
  final lim = r['lim'];
  if (lim is Map && lim['t'] == 'date' && '${lim['v'] ?? ''}'.isNotEmpty && k.compareTo('${lim['v']}') > 0) {
    return false;
  }
  final s = pk(bd), d = pk(k);
  if (!rpHit(r, s, d)) return false;
  if (lim is Map && lim['t'] == 'count') {
    var c = 1;
    var x = DateTime(s.year, s.month, s.day + 1);
    var g = 0;
    while (keyOf(x).compareTo(k) <= 0 && g++ < 4000) {
      if (rpHit(r, s, x)) c++;
      x = DateTime(x.year, x.month, x.day + 1);
    }
    final v = asInt(lim['v'], 1);
    return c <= (v == 0 ? 1 : v);
  }
  return true;
}

Map<String, dynamic> rpClone(Map r) => {
      't': r['t'],
      'n': r['n'],
      'wd': [for (final x in (r['wd'] as List? ?? const [])) asInt(x)],
      'mo': r['mo'] ?? 'num',
      'lim': {
        't': (r['lim'] is Map ? r['lim']['t'] : null) ?? 'none',
        'v': (r['lim'] is Map ? r['lim']['v'] : null) ?? '',
      },
    };

/// Asl `rpFromOld`.
Map<String, dynamic>? rpFromOld(Map b) {
  Map<String, dynamic> lim() => {'t': 'none', 'v': ''};
  switch (b['rep']) {
    case 'daily':
      return {'t': 'day', 'n': 1, 'wd': <int>[], 'mo': 'num', 'lim': lim()};
    case 'weekdays':
      return {'t': 'week', 'n': 1, 'wd': [1, 2, 3, 4, 5], 'mo': 'num', 'lim': lim()};
    case 'weekly':
      return {'t': 'week', 'n': 1, 'wd': [jsDay(pk('${b['d']}'))], 'mo': 'num', 'lim': lim()};
  }
  return null;
}

bool occurs(Map b, String k) {
  if (b['rp'] is Map) return occursRp(b, k);
  final rep = b['rep'];
  final bd = '${b['d']}';
  if (rep == 'none' || rep == 'rp') return bd == k;
  if (k.compareTo(bd) < 0) return false;
  final w = jsDay(pk(k));
  if (rep == 'weekdays') return w >= 1 && w <= 5;
  if (rep == 'weekly') return w == jsDay(pk(bd));
  return true;
}

class DaySeg {
  final Map<String, dynamic> b;
  final int s;
  final int e;
  final bool tail;
  const DaySeg(this.b, this.s, this.e, {this.tail = false});
}

/// Asl `daySegs(k)`: o'sha kundagi bloklar (yarim tundan oshganlarning
/// ertasi kungi "dumi" ham).
List<DaySeg> daySegs(Map<String, dynamic> data, String k) {
  final r = <DaySeg>[];
  final pv = prevKey(k);
  for (final raw in (data['blocks'] as List? ?? const [])) {
    if (raw is! Map) continue;
    final b = raw.cast<String, dynamic>();
    final String? ss = b['s']?.toString(), ee = b['e']?.toString();
    if (ss == null || ee == null || !ss.contains(':') || !ee.contains(':')) continue;
    final s = m2(ss), e = m2(ee);
    final w = e <= s;
    if (occurs(b, k)) r.add(DaySeg(b, s, w ? 1440 : e));
    if (w && e > 0 && occurs(b, pv)) r.add(DaySeg(b, 0, e, tail: true));
  }
  // Barqaror saralash (JS sort kabi).
  final idx = <DaySeg, int>{for (var i = 0; i < r.length; i++) r[i]: i};
  r.sort((a, c) => a.s != c.s ? a.s.compareTo(c.s) : idx[a]!.compareTo(idx[c]!));
  return r;
}

// ---------------------------------------------------------------------------
// Takrorlash matnlari (uz)
// ---------------------------------------------------------------------------

String rpNm(String t, int n) {
  switch (t) {
    case 'day':
      return n > 1 ? 'Har $n kunda' : 'Har kuni';
    case 'week':
      return n > 1 ? 'Har $n haftada' : 'Har hafta';
    case 'month':
      return n > 1 ? 'Har $n oyda' : 'Har oy';
    case 'year':
      return n > 1 ? 'Har $n yilda' : 'Har yil';
  }
  return '';
}

String rpWdTxt(Map r) {
  final w = _rpWd(r)..sort((a, b) => kRpWeekOrder.indexOf(a).compareTo(kRpWeekOrder.indexOf(b)));
  if (w.join(',') == '1,2,3,4,5') return 'Dush–Juma';
  return w.map((d) => kWeekShort[d]).join(', ');
}

String rpTitle(Map r) {
  final n = asInt(r['n'], 1) < 1 ? 1 : asInt(r['n'], 1);
  var s = rpNm('${r['t']}', n);
  if (r['t'] == 'week' && _rpWd(r).isNotEmpty) s += ' (${rpWdTxt(r)})';
  return s;
}

String limTxt(dynamic l) {
  if (l is! Map || l['t'] == 'none' || '${l['v'] ?? ''}'.isEmpty) return 'Cheklovsiz';
  if (l['t'] == 'date') return 'sanagacha ${l['v']}';
  return '${l['v']} marta';
}

String rpLabel(Map r) {
  var s = rpTitle(r);
  final l = r['lim'];
  if (l is Map && l['t'] != 'none' && '${l['v'] ?? ''}'.isNotEmpty) s += ' · ${limTxt(l)}';
  return s;
}

const Map<String, String> _repOld = {
  'none': '',
  'daily': ' · har kuni',
  'weekdays': ' · Dush–Juma',
  'weekly': ' · har hafta',
};

String repTxt(Map b) {
  if (b['rp'] is Map) return ' · ${rpLabel(b['rp'] as Map)}';
  return _repOld['${b['rep']}'] ?? '';
}

String reminderLabel(int m) {
  for (final o in kReminderOpts) {
    if (o.$1 == m) return o.$2;
  }
  return '$m daqiqa oldin';
}

/// Blok eslatmalari uchun: `n` (daqiqa oldin) berilgan bloklarning
/// [from] dan boshlab [days] kun ichidagi ishga tushish vaqtlari.
List<({String id, DateTime at, String title, String body})> blockReminders(
  Map<String, dynamic> data,
  DateTime from, {
  int days = 7,
}) {
  final out = <({String id, DateTime at, String title, String body})>[];
  final blocks = (data['blocks'] as List? ?? const []);
  final bdone = (data['bdone'] as Map? ?? const {});
  for (final raw in blocks) {
    if (raw is! Map) continue;
    final b = raw.cast<String, dynamic>();
    final nv = b['n'];
    if (nv == null || nv == '') continue;
    final n = asInt(nv, -1);
    if (n < 0) continue;
    final ss = b['s']?.toString(), ee = b['e']?.toString();
    if (ss == null || ee == null || !ss.contains(':') || !ee.contains(':')) continue;
    final s = m2(ss);
    final a = actOf(data, b['a']);
    final title = '${b['title'] ?? ''}'.isNotEmpty ? '${b['title']}' : '${a['n']}';
    for (var k = 0; k <= days; k++) {
      final day = DateTime(from.year, from.month, from.day + k);
      final dk = keyOf(day);
      if (!occurs(b, dk)) continue;
      if (bdone['${idStr(b['id'])}|$dk'] != null) continue;
      final at = DateTime(day.year, day.month, day.day, s ~/ 60, s % 60).subtract(Duration(minutes: n));
      if (!at.isAfter(from)) continue;
      out.add((
        id: 'blk_${idStr(b['id'])}_$dk',
        at: at,
        title: title,
        body: n == 0 ? 'Vaqti bo’ldi · $ss–$ee' : '$n daqiqadan so’ng · $ss–$ee',
      ));
    }
  }
  return out;
}
