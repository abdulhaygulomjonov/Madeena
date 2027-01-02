import '../../core/models/keys.dart';
import 'dart:math' as math;
import '../../core/storage/original_import.dart';
import 'original_common.dart';

/// Formula, nusxa/joylash va CSV: block-04.js dan ko'chirilgan (Flutter'siz, toza Dart).

typedef _Get = double Function(String name);
typedef FxNode = double Function(_Get get);

/// Formulani o'qiydi; xato bo'lsa FormatException. [refs] ga ustun nomlari yoziladi.
FxNode fxParse(String s, [List<String>? refs]) {
  var p = 0;
  String peek() {
    while (p < s.length && s[p].trim().isEmpty) {
      p++;
    }
    return p < s.length ? s[p] : '';
  }

  Never fail() => throw const FormatException('Formula noto\'g\'ri');
  late FxNode Function() expr, unary;

  FxNode atom() {
    final c = peek();
    if (c == '(') {
      p++;
      final e = expr();
      if (peek() != ')') fail();
      p++;
      return e;
    }
    if (c == '[') {
      final j = s.indexOf(']', p);
      if (j < 0) fail();
      final name = s.substring(p + 1, j);
      p = j + 1;
      refs?.add(name);
      return (g) => g(name);
    }
    final number = RegExp(r'^(\d+\.?\d*|\.\d+)').firstMatch(s.substring(p));
    if (number != null) {
      p += number[0]!.length;
      final v = double.parse(number[0]!);
      return (_) => v;
    }
    final call = RegExp(r'^([A-Za-z]+)\s*\(').firstMatch(s.substring(p));
    if (call == null) fail();
    p += call[0]!.length;
    final args = <FxNode>[];
    if (peek() == ')') {
      p++;
    } else {
      while (true) {
        args.add(expr());
        final d = peek();
        p++;
        if (d == ')') break;
        if (d != ',') fail();
      }
    }
    final name = call[1]!.toUpperCase();
    if (!const ['SUM', 'AVG', 'MIN', 'MAX', 'ABS', 'ROUND'].contains(name)) fail();
    return (g) {
      final v = [for (final a in args) a(g)];
      final sum = v.fold<double>(0, (a, b) => a + b);
      switch (name) {
        case 'SUM':
          return sum;
        case 'AVG':
          return v.isEmpty ? 0 : sum / v.length;
        case 'MIN':
          return v.isEmpty ? double.infinity : v.reduce(math.min);
        case 'MAX':
          return v.isEmpty ? double.negativeInfinity : v.reduce(math.max);
        case 'ABS':
          return v.isEmpty ? double.nan : v[0].abs();
        default:
          if (v.isEmpty) return double.nan;
          final k = math.pow(10, v.length > 1 ? v[1] : 0).toDouble();
          return (v[0] * k).roundToDouble() / k;
      }
    };
  }

  FxNode power() {
    final a = atom();
    if (peek() != '^') return a;
    p++;
    final b = unary();
    return (g) => math.pow(a(g), b(g)).toDouble();
  }

  unary = () {
    final c = peek();
    if (c == '-') {
      p++;
      final a = unary();
      return (g) => -a(g);
    }
    if (c == '+') {
      p++;
      return unary();
    }
    return power();
  };

  FxNode term() {
    var a = unary();
    while (true) {
      final o = peek();
      if (o != '*' && o != '/' && o != '%') return a;
      p++;
      final x = a, y = unary();
      a = o == '*' ? (g) => x(g) * y(g) : (o == '/' ? (g) => x(g) / y(g) : (g) => x(g).remainder(y(g)));
    }
  }

  expr = () {
    var a = term();
    while (true) {
      final o = peek();
      if (o != '+' && o != '-') return a;
      p++;
      final x = a, y = term();
      a = o == '+' ? (g) => x(g) + y(g) : (g) => x(g) - y(g);
    }
  };

  final result = expr();
  if (peek() != '') fail();
  return result;
}

Map? colByName(Map table, String name) {
  final n = name.trim().toLowerCase();
  for (final c in table[K.cols] as List) {
    if ('${c[K.n]}'.trim().toLowerCase() == n) return c as Map;
  }
  return null;
}

final _fxNodes = <String, FxNode>{};

double? fxValue(Map table, Map row, Map col, [int depth = 0]) {
  try {
    final src = '${col[K.fx] ?? ''}';
    // Formula matni bir marta o'qiladi (xatolisi keshga tushmaydi).
    final node = _fxNodes[src] ??= fxParse(src);
    final v = node((name) {
      final c = colByName(table, name);
      if (c == null) return 0;
      if (c[K.t] == 'formula') return depth > 6 ? 0 : fxValue(table, row, c, depth + 1) ?? 0;
      final x = row[K.v]['${c[K.id]}'];
      if (c[K.t] == 'check') return jsTruthy(x) ? 1 : 0;
      return double.tryParse('${x ?? ''}') ?? 0;
    });
    return v.isFinite ? v : null;
  } on FormatException {
    return null;
  }
}

String? parseDate(String s) {
  s = s.trim();
  int y, m, d;
  var x = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})$').firstMatch(s);
  if (x != null) {
    y = int.parse(x[1]!);
    m = int.parse(x[2]!);
    d = int.parse(x[3]!);
  } else if ((x = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{2,4})$').firstMatch(s)) != null) {
    m = int.parse(x![1]!);
    d = int.parse(x[2]!);
    y = int.parse(x[3]!);
    if (m > 12 && d <= 12) {
      final t = m;
      m = d;
      d = t;
    }
  } else if ((x = RegExp(r'^(\d{1,2})[.\-](\d{1,2})[.\-](\d{2,4})$').firstMatch(s)) != null) {
    d = int.parse(x![1]!);
    m = int.parse(x[2]!);
    y = int.parse(x[3]!);
  } else {
    return null;
  }
  if (y < 100) y += 2000;
  final date = DateTime(y, m, d);
  if (date.year != y || date.month != m || date.day != d) return null;
  return isoDate(date);
}

/// Joylangan matnni ustun turiga o'giradi (null = bo'sh).
Object? convertText(Map col, String s) {
  switch (col[K.t]) {
    case 'check':
      return RegExp(r'^(1|true|x|✓|✔|yes|ha|\+|ok|да)$', caseSensitive: false).hasMatch(s.trim()) ? 1 : null;
    case 'amount':
      var n = s.replaceAll(RegExp(r'[\s ]'), '');
      n = n.contains(',') && n.contains('.') ? n.replaceAll(',', '') : n.replaceAll(',', '.');
      return num.tryParse(n);
    case 'date':
      return parseDate(s);
    default:
      return s.isEmpty ? null : s;
  }
}

String quoteCell(String s, String sep) =>
    s.contains(sep) || s.contains('\n') || s.contains('\r') || s.contains('"') ? '"${s.replaceAll('"', '""')}"' : s;

/// TSV (sep = tab) va CSV (sep = vergul) o'qish.
List<List<String>> parseDelimited(String s, String sep) {
  if (s.startsWith('﻿')) s = s.substring(1);
  final rows = <List<String>>[];
  var row = <String>[];
  var f = '';
  var q = false;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (q) {
      if (ch != '"') {
        f += ch;
      } else if (i + 1 < s.length && s[i + 1] == '"') {
        f += '"';
        i++;
      } else {
        q = false;
      }
    } else if (ch == '"' && f.isEmpty) {
      q = true;
    } else if (ch == sep) {
      row.add(f);
      f = '';
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < s.length && s[i + 1] == '\n') i++;
      row.add(f);
      rows.add(row);
      row = <String>[];
      f = '';
    } else {
      f += ch;
    }
  }
  if (f.isNotEmpty || row.isNotEmpty) {
    row.add(f);
    rows.add(row);
  }
  return rows;
}

String tableCsv(Map table) {
  final cols = table[K.cols] as List;
  final lines = [cols.map((c) => quoteCell('${c[K.n]}', ',')).join(',')];
  for (final r in table[K.rows] as List) {
    lines.add(cols.map((c) {
      if (c[K.t] == 'image') return '';
      final v = c[K.t] == 'formula' ? fmtNum(fxValue(table, r as Map, c as Map)) : '${r[K.v]['${c[K.id]}'] ?? ''}';
      return quoteCell(v, ',');
    }).join(','));
  }
  return lines.join('\n');
}

Map<String, Object?> tableFromCsv(String name, String csv, List<Object?> tags) {
  final data = parseDelimited(csv, ',');
  if (data.isEmpty) throw const FormatException('CSV bo\'sh');
  final body = data.sublist(1);
  final cols = <Map<String, Object?>>[];
  for (var j = 0; j < data.first.length; j++) {
    final vals = [for (final r in body) if (j < r.length && r[j].isNotEmpty) r[j]];
    var type = 'text';
    if (vals.isNotEmpty && vals.every((x) => RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(x))) {
      type = 'date';
    } else if (vals.isNotEmpty && vals.every((x) => num.tryParse(x) != null)) {
      type = 'amount';
    }
    final n = data.first[j];
    cols.add({K.id: newId(), K.n: n.isEmpty ? 'Ustun ${j + 1}' : n, K.t: type, K.w: colWidths[type]});
  }
  final rows = <Map<String, Object?>>[];
  for (final r in body) {
    if (r.every((x) => x.isEmpty)) continue;
    final v = <String, Object?>{};
    for (var j = 0; j < cols.length && j < r.length; j++) {
      if (r[j].isEmpty) continue;
      v['${cols[j][K.id]}'] = cols[j][K.t] == 'amount' ? num.parse(r[j]) : r[j];
    }
    rows.add({K.id: newId(), K.v: v});
  }
  return {
    K.id: newId(), K.n: name, K.tags: tags, K.cols: cols, K.rows: rows,
    K.m: DateTime.now().millisecondsSinceEpoch, K.cfg: {K.sum: true, K.rh: 'n'}, K.f: null, K.s: null,
  };
}
