import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Snapshot (`{data, ls, x}`) <-> alohida yozuvlar. Kalit: `<tur>-<id>`.
class RecordCodec {
  RecordCodec._();

  static const _lists = ['tasks', 'dates', 'daily', 'blocks', 'acts', 'lib', 'cats', 'ttags', 'stw'];
  static const _maps = ['log', 'bdone', 'sn', 'zk'];
  static const _prefLists = {'tl': 'home-timeline', 'memo': 'nd-memos'};
  static const _ndLists = {'ses': 'ses', 'ftask': 'tasks'};

  /// `x` ichidagi qo'shimcha bo'limlar: profil rasmi va telefon (native) sozlamalari.
  static const _extras = ['avatar', 'native'];

  /// Bitta hujjat sig'imidan katta rasm yuborilmaydi (bulutdagisi o'zgarmay qoladi).
  static const _maxExtra = 850000;

  /// Alohida hisoblanadigan yoki faqat shu telefonga tegishli sozlamalar.
  static const _skip = {
    'home-timeline', 'nd-memos', 'nd-v1', 'zk-total', 'zk-today', 'zk-count', 'zk-day',
  };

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
    if (item is Map) id = '${item['id'] ?? (kind == 'ses' ? item['t'] ?? '' : '')}';
    if (id.isEmpty || id.length > 80 || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      id = sha1.convert(utf8.encode(id.isEmpty ? canonical(item) : id)).toString();
    }
    return '$kind-$id';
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

  static Map<String, dynamic> _map(Object? v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  static Map<String, String> project(Map<String, dynamic> pack) {
    final out = <String, String>{};
    final data = _map(pack['data']);
    final x = _map(pack['x']);
    final prefs = _map(x['prefs']);
    void addAll(String kind, Object? list) {
      if (list is! List) return;
      for (final item in list) {
        out[keyFor(kind, item)] = canonical(item);
      }
    }

    for (final l in _lists) {
      addAll(l, data[l]);
    }
    final tb = _map(data['tb']);
    addAll('tbl', tb['tables']);
    addAll('tag', tb['tags']);
    for (final m in _maps) {
      if (data[m] != null) out['data-$m'] = canonical(data[m]);
    }
    _prefLists.forEach((kind, key) => addAll(kind, _decode(prefs[key])));
    final nd = _map(_decode(prefs['nd-v1']));
    _ndLists.forEach((kind, key) => addAll(kind, nd[key]));
    final rest = {...nd}..removeWhere((k, _) => k == 'run' || k == 'ses' || k == 'tasks' || k == 'nx');
    if (rest.isNotEmpty) out['pref-nd-v1'] = canonical(rest);
    for (final e in prefs.entries) {
      final k = e.key;
      if (_skip.contains(k) || k.startsWith('g-') || k.startsWith('sync-')) continue;
      if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(k) || e.value == null) continue;
      out['pref-$k'] = canonical(e.value);
    }
    for (final name in _extras) {
      if (!x.containsKey(name)) continue;
      // Rasm yo'qligi bo'sh obyekt: o'chirish ham boshqa qurilmaga yetib boradi.
      final json = canonical(x[name] ?? <String, dynamic>{});
      if (json.length <= _maxExtra) out['ext-$name'] = json;
    }
    return out;
  }

  /// [changes]: kalit -> yangi JSON; `null` = o'chirish. [pack] joyida o'zgaradi;
  /// qaytgan to'plam — yozilishi kerak bo'lgan SharedPreferences kalitlari
  /// va `ext-*` (alohida tiklanadigan bo'limlar).
  static Set<String> apply(Map<String, dynamic> pack, Map<String, String?> changes) {
    final data = _map(pack['data']);
    final x = _map(pack['x']);
    final prefs = _map(x['prefs']);
    final ls = _map(pack['ls']);
    final tb = _map(data['tb']);
    final touched = <String>{};

    void setPref(String key, Object? value) {
      prefs[key] = value;
      if (ls.containsKey(key)) ls[key] = value;
      touched.add(key);
    }

    List<dynamic> patch(Object? list, String kind, String key, String? json) {
      final out = list is List ? List<dynamic>.from(list) : <dynamic>[];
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
      } else if (kind == 'tbl' || kind == 'tag') {
        final f = kind == 'tbl' ? 'tables' : 'tags';
        tb[f] = patch(tb[f], kind, c.key, json);
        data['tb'] = tb;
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
        final nd = _map(_decode(prefs['nd-v1']));
        final f = _ndLists[kind]!;
        nd[f] = patch(nd[f], kind, c.key, json);
        setPref('nd-v1', jsonEncode(nd));
      } else if (kind == 'pref' && json != null) {
        if (name == 'nd-v1') {
          final nd = _map(_decode(prefs['nd-v1']))..addAll(_map(jsonDecode(json)));
          setPref('nd-v1', jsonEncode(nd));
        } else {
          setPref(name, jsonDecode(json));
        }
      }
    }
    pack['data'] = data;
    pack['ls'] = ls;
    pack['x'] = x..['prefs'] = prefs;
    return touched;
  }
}
