import '../models/keys.dart';
import 'dart:convert';

/// Zaxira konvertini mayda yozuvlarga bo'ladi va qayta yig'adi (sof Dart).
class Rec {
  final String kind;
  final int parent;
  final int pos;
  final String json;
  const Rec(this.kind, this.parent, this.pos, this.json);
}

/// Ro'yxatlarni bo'shatib, har elementini alohida yozuvga chiqaradi.
/// Bo'sh `[]` joyida qoladi: kalit bor-yo'qligi yo'qolmaydi.
Map<String, Object?> _strip(Map src, String prefix, List<Rec> out) {
  final m = Map<String, Object?>.from(src);
  for (final e in m.entries.toList()) {
    final v = e.value;
    if (v is! List) continue;
    for (var i = 0; i < v.length; i++) {
      out.add(Rec('$prefix${e.key}', 0, i, jsonEncode(v[i])));
    }
    m[e.key] = <Object?>[];
  }
  return m;
}

List<Rec> splitEnv(Map<String, Object?> env) {
  final out = <Rec>[];
  final root = Map<String, Object?>.from(env);
  final ls = root[K.ls];
  if (ls is Map) {
    var i = 0;
    for (final e in ls.entries) {
      out.add(Rec('ls', 0, i++, jsonEncode([e.key, e.value])));
    }
    root[K.ls] = <String, Object?>{};
  }
  final data = root[K.data];
  if (data is Map) {
    final d = Map<String, Object?>.from(data);
    final tb = d[K.tb];
    if (tb is Map) {
      final t = Map<String, Object?>.from(tb);
      final tables = t[K.tables];
      if (tables is List) {
        for (var i = 0; i < tables.length; i++) {
          final table = Map<String, Object?>.from(tables[i] as Map);
          final rows = table[K.rows];
          if (rows is List) {
            for (var j = 0; j < rows.length; j++) {
              out.add(Rec('row', i, j, jsonEncode(rows[j])));
            }
            table[K.rows] = <Object?>[];
          }
          out.add(Rec('table', 0, i, jsonEncode(table)));
        }
        t[K.tables] = <Object?>[];
      }
      out.add(Rec('tb', 0, 0, jsonEncode(t)));
      d.remove('tb');
    }
    out.add(Rec('data', 0, 0, jsonEncode(_strip(d, 'd:', out))));
    root[K.data] = <String, Object?>{};
  }
  out.add(Rec('root', 0, 0, jsonEncode(root)));
  return out;
}

Map<String, Object?> joinEnv(List<Rec> recs) {
  final sorted = [...recs]..sort((a, b) {
      final p = a.parent.compareTo(b.parent);
      return p != 0 ? p : a.pos.compareTo(b.pos);
    });
  List<Rec> of(String kind) => [for (final r in sorted) if (r.kind == kind) r];
  Map<String, Object?> one(Rec r) => jsonDecode(r.json) as Map<String, Object?>;

  final env = one(of('root').single);
  for (final r in of('ls')) {
    final kv = jsonDecode(r.json) as List;
    (env[K.ls] as Map)[kv[0] as String] = kv[1];
  }
  final dataRecs = of('data');
  if (dataRecs.isEmpty) return env;
  final data = one(dataRecs.single);
  for (final r in sorted) {
    if (r.kind.startsWith('d:')) {
      (data[r.kind.substring(2)] as List).add(jsonDecode(r.json));
    }
  }
  final tbRecs = of('tb');
  if (tbRecs.isNotEmpty) {
    final tb = one(tbRecs.single);
    final tables = of('table');
    for (final r in tables) {
      (tb[K.tables] as List).add(one(r));
    }
    for (final r in of('row')) {
      ((tb[K.tables] as List)[r.parent][K.rows] as List).add(jsonDecode(r.json));
    }
    data[K.tb] = tb;
  }
  env[K.data] = data;
  return env;
}

/// Kalitlar tartibiga bog'liq bo'lmagan to'liq solishtirish.
bool sameJson(Object? a, Object? b) {
  if (a is Map && b is Map) {
    return a.length == b.length && a.keys.every((k) => b.containsKey(k) && sameJson(a[k], b[k]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameJson(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
