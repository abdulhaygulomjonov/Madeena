import '../models/keys.dart';
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Snapshot (`{data, ls, x}`) <-> alohida yozuvlar. Kalit: `<tur>-<id>`.
class RecordCodec {
  RecordCodec._();

  static const _lists = ['tasks', 'dates', 'daily', 'blocks', 'acts', 'lib', 'cats', 'ttags', 'stw'];
  static const _maps = ['log', 'bdone', 'sn', 'zk'];
  static const _prefLists = {K.tl: 'home-timeline', K.memo: 'nd-memos'};
  static const _ndLists = {K.ses: 'ses', K.ftask: 'tasks'};

  /// `x` ichidagi qo'shimcha bo'limlar: profil rasmi va telefon (native) sozlamalari.
  static const _extras = ['avatar', 'native'];

  /// Bitta hujjat sig'imidan katta rasm yuborilmaydi (bulutdagisi o'zgarmay qoladi).
  static const _maxExtra = 850000;

  /// Alohida hisoblanadigan yoki faqat shu telefonga tegishli sozlamalar.
  static const _skip = {
    'home-timeline', 'nd-memos', 'nd-v1', 'zk-total', 'zk-today', 'zk-count', 'zk-day',
    'zk-per-own', 'zk-per-count', 'zk-pending', 'zk-per-pending', 'zk-reset-request',
  };

  /// Faqat shu telefonga tegishli yozuv (tezlik sinovi, jadvalda turgan joy): har safar
  /// o'zgaradi, bulutga yuborilsa keraksiz sinxron va qayta yozishni keltirib chiqaradi.
  static bool localOnly(String key) => key == 'pref-db-test' || key.startsWith('pref-grid-pos-');

  /// Sinxron paytida bosilgan zikr ustidan yozilmasligi uchun solishtiriladi.
  static const zikrStampKey = 'zk-live';
  static const zikrSourceKeys = [K.zkTotal, K.zkPending, K.zkPerOwn, K.zkPerPending, K.zkResetRequest];

  static String zikrStamp(Object? Function(String key) value) =>
      jsonEncode([for (final k in zikrSourceKeys) '${value(k) ?? ''}']);

  static String collectionOf(String key) {
    switch (key.split('-').first) {
      case 'tasks':
        return 'tasks';
      case 'dates':
        return 'dates';
      case 'daily':
      case 'blocks':
      case 'acts':
        return 'blocks';
      case 'tbl':
      case 'row':
        return 'tables';
      case 'tl':
        return 'timeline';
      case 'memo':
        return 'memos';
      case 'pref':
        return 'prefs';
      default:
        return 'meta';
    }
  }

  /// `pref`, `data` va `ext` yozuvlari hech qachon o'chirilmaydi.
  static bool deletable(String key) => !key.startsWith('pref-') && !key.startsWith('data-') && !key.startsWith('ext-');

  static String keyFor(String kind, Object? item) {
    var id = '';
    if (item is Map) id = '${item[K.id] ?? (kind == 'ses' ? item[K.t] ?? '' : '')}';
    if (id.isEmpty || id.length > 80 || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      id = sha1.convert(utf8.encode(id.isEmpty ? canonical(item) : id)).toString();
    }
    return '$kind-$id';
  }

  /// Jadval qatorlari alohida yozuv: `row-<hash>` = `{t: jadval kaliti, r: qator}`.
  /// Jadval yozuvida qatorlar o'rniga faqat tartib (`ro`) turadi.
  static Map<String, Object?> _rowsOf(String tableKey, Object? rows) {
    final out = <String, Object?>{};
    if (rows is! List) return out;
    final seen = <String, int>{};
    for (final row in rows) {
      final id = keyFor('r', row);
      final n = seen[id] = (seen[id] ?? 0) + 1; // takror id qator yo'qotmasin
      final hash = sha1.convert(utf8.encode('$tableKey|$id|$n')).toString().substring(0, 16);
      out['row-$hash'] = row;
    }
    return out;
  }

  static Map<String, String> _tableRecords(String key, Map table) {
    final rows = _rowsOf(key, table[K.rows]);
    return {
      for (final e in rows.entries) e.key: canonical({K.t: key, K.r: e.value}),
      key: canonical({...table}
        ..remove('rows')
        ..['ro'] = [for (final k in rows.keys) k.substring(4)]),
    };
  }

  /// Eski ko'rinishdagi (qatorlari ichida) jadval yozuvini yangisiga ajratadi.
  /// `null` — yozuv eski ko'rinishda emas.
  static Map<String, String>? split(String key, String? json) {
    if (!key.startsWith('tbl-') || json == null) return null;
    final table = jsonDecode(json);
    if (table is! Map || !table.containsKey('rows')) return null;
    return _tableRecords(key, table);
  }

  static void _applyTables(Map<String, Object?> tb, Map<String, String?> changes) {
    final list = tb[K.tables] is List ? tb[K.tables] as List : const [];
    final tables = <String, Object?>{for (final t in list) keyFor('tbl', t): t};
    final rows = <String, Map<String, Object?>>{
      for (final e in tables.entries) e.key: _rowsOf(e.key, e.value is Map ? (e.value as Map)[K.rows] : null),
    };
    final order = <String, List<String>>{};
    final dirty = <String>{};

    for (final c in changes.entries) {
      if (!c.key.startsWith('tbl-')) continue;
      final json = c.value;
      if (json == null) {
        tables.remove(c.key);
        continue;
      }
      final header = Map<String, Object?>.from(jsonDecode(json) as Map);
      final ro = header.remove('ro');
      if (ro is List) order[c.key] = [for (final h in ro) 'row-$h'];
      tables[c.key] = header;
      rows.putIfAbsent(c.key, () => <String, Object?>{});
      dirty.add(c.key);
    }

    for (final c in changes.entries) {
      if (!c.key.startsWith('row-')) continue;
      final json = c.value;
      if (json == null) {
        for (final e in rows.entries) {
          if (e.value.containsKey(c.key)) {
            e.value.remove(c.key);
            dirty.add(e.key);
          }
        }
        continue;
      }
      final rec = jsonDecode(json) as Map;
      final t = '${rec[K.t]}';
      if (!tables.containsKey(t)) continue; // jadvali hali kelmagan
      rows[t]![c.key] = rec[K.r];
      dirty.add(t);
    }

    for (final key in dirty) {
      final table = tables[key];
      if (table is! Map) continue;
      final left = Map<String, Object?>.from(rows[key]!);
      final out = <Object?>[];
      for (final h in order[key] ?? const <String>[]) {
        if (left.containsKey(h)) out.add(left.remove(h));
      }
      out.addAll(left.values);
      table[K.rows] = out;
    }
    tb[K.tables] = tables.values.toList();
  }

  static String canonical(Object? v) {
    Object? sorted(Object? x) {
      if (x is Map) {
        final keys = x.keys.map((k) => '$k').toList()..sort();
        return {for (final k in keys) k: sorted(x[k])};
      }
      if (x is List) return x.map(sorted).toList();
      return x;
    }

    return jsonEncode(sorted(v));
  }

  static Object? _decode(Object? raw) {
    if (raw is! String) return raw;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  static Map<String, Object?> _map(Object? v) =>
      v is Map ? Map<String, Object?>.from(v) : <String, Object?>{};

  static Map<String, String> project(Map<String, Object?> pack) {
    final out = <String, String>{};
    final data = _map(pack[K.data]);
    final x = _map(pack[K.x]);
    final prefs = _map(x[K.prefs]);
    void addAll(String kind, Object? list) {
      if (list is! List) return;
      for (final item in list) {
        out[keyFor(kind, item)] = canonical(item);
      }
    }

    for (final l in _lists) {
      addAll(l, data[l]);
    }
    final tb = _map(data[K.tb]);
    final tables = tb[K.tables];
    if (tables is List) {
      for (final t in tables) {
        final key = keyFor('tbl', t);
        if (t is Map) {
          out.addAll(_tableRecords(key, t));
        } else {
          out[key] = canonical(t);
        }
      }
    }
    addAll('tag', tb[K.tags]);
    for (final m in _maps) {
      if (data[m] != null) out['data-$m'] = canonical(data[m]);
    }
    _prefLists.forEach((kind, key) => addAll(kind, _decode(prefs[key])));
    final nd = _map(_decode(prefs[K.ndV1]));
    _ndLists.forEach((kind, key) => addAll(kind, nd[key]));
    final rest = {...nd}..removeWhere((k, _) => k == 'run' || k == 'ses' || k == 'tasks' || k == 'nx');
    if (rest.isNotEmpty) out[K.prefNdV1] = canonical(rest);
    for (final e in prefs.entries) {
      final k = e.key;
      if (_skip.contains(k) || k.startsWith('g-') || k.startsWith('sync-')) continue;
      if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(k) || e.value == null) continue;
      if (localOnly('pref-$k')) continue;
      out['pref-$k'] = canonical(e.value);
    }
    for (final name in _extras) {
      if (!x.containsKey(name)) continue;
      // Rasm yo'qligi bo'sh obyekt: o'chirish ham boshqa qurilmaga yetib boradi.
      final json = canonical(x[name] ?? <String, Object?>{});
      if (json.length <= _maxExtra) out['ext-$name'] = json;
    }
    return out;
  }

  /// [changes]: kalit -> yangi JSON; `null` = o'chirish. [pack] joyida o'zgaradi;
  /// qaytgan to'plam — yozilishi kerak bo'lgan SharedPreferences kalitlari
  /// va `ext-*` (alohida tiklanadigan bo'limlar).
  static Set<String> apply(Map<String, Object?> pack, Map<String, String?> changes) {
    final data = _map(pack[K.data]);
    final x = _map(pack[K.x]);
    final prefs = _map(x[K.prefs]);
    final ls = _map(pack[K.ls]);
    final tb = _map(data[K.tb]);
    final touched = <String>{};

    void setPref(String key, Object? value) {
      prefs[key] = value;
      if (ls.containsKey(key)) ls[key] = value;
      touched.add(key);
    }

    List<Object?> patch(Object? list, String kind, String key, String? json) {
      final out = list is List ? List<Object?>.from(list) : <Object?>[];
      final i = out.indexWhere((e) => keyFor(kind, e) == key);
      if (json == null) {
        if (i >= 0) out.removeAt(i);
      } else if (i >= 0) {
        out[i] = jsonDecode(json);
      } else {
        out.add(jsonDecode(json));
      }
      return out;
    }

    for (final c in changes.entries) {
      final dash = c.key.indexOf('-');
      final kind = c.key.substring(0, dash);
      final name = c.key.substring(dash + 1);
      final json = c.value;
      if (_lists.contains(kind)) {
        data[kind] = patch(data[kind], kind, c.key, json);
      } else if (kind == 'tbl' || kind == 'row') {
        continue; // quyida birga qo'llanadi
      } else if (kind == 'tag') {
        tb[K.tags] = patch(tb[K.tags], kind, c.key, json);
        data[K.tb] = tb;
      } else if (kind == 'ext') {
        if (json != null) {
          x[name] = jsonDecode(json);
          touched.add(c.key);
        }
      } else if (kind == 'data') {
        if (json != null) data[name] = jsonDecode(json);
      } else if (_prefLists.containsKey(kind)) {
        final key = _prefLists[kind]!;
        setPref(key, jsonEncode(patch(_decode(prefs[key]), kind, c.key, json)));
      } else if (_ndLists.containsKey(kind)) {
        final nd = _map(_decode(prefs[K.ndV1]));
        final f = _ndLists[kind]!;
        nd[f] = patch(nd[f], kind, c.key, json);
        setPref('nd-v1', jsonEncode(nd));
      } else if (kind == 'pref' && json != null) {
        if (name == 'nd-v1') {
          final nd = _map(_decode(prefs[K.ndV1]))..addAll(_map(jsonDecode(json)));
          setPref('nd-v1', jsonEncode(nd));
        } else {
          setPref(name, jsonDecode(json));
        }
      }
    }
    if (changes.keys.any((k) => k.startsWith('tbl-') || k.startsWith('row-'))) {
      _applyTables(tb, changes);
      data[K.tb] = tb;
    }
    pack[K.data] = data;
    pack[K.ls] = ls;
    pack[K.x] = x..['prefs'] = prefs;
    return touched;
  }
}
