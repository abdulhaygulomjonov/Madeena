import '../models/keys.dart';
import 'dart:convert';

import 'record_codec.dart';

/// Uch tomonlama birlashtirish: [base] — oxirgi kelishilgan holat.
///
/// Faqat bir tomon o'zgartirgan maydon o'sha tomondan olinadi; bir tomonda o'chirilgan
/// element qaytmaydi; yulduz sarfi va bonus ikkala qurilmadan qo'shiladi.
/// Aynan bitta maydonni ikkala tomon o'zgartirsa, telefondagi qiymat qoladi.
class RecordMerge {
  RecordMerge._();

  static const _additive = {'spent', 'bonus'};
  static const Object _none = Object();

  static String merge(String? base, String local, String remote) => RecordCodec.canonical(_value(
        base == null ? _none : jsonDecode(base),
        jsonDecode(local),
        jsonDecode(remote),
        '',
      ));

  static bool _same(Object? a, Object? b) =>
      !identical(a, _none) && !identical(b, _none) && RecordCodec.canonical(a) == RecordCodec.canonical(b);

  static Object? _value(Object? b, Object? l, Object? r, String key) {
    if (_same(l, r)) return l;
    if (_same(l, b)) return r;
    if (_same(r, b)) return l;
    if (l is Map && r is Map) return _map(b is Map ? b : null, l, r);
    if (l is List && r is List) return _list(b is List ? b : const [], l, r);
    if (l is String && r is String) {
      final dl = _nested(l);
      final dr = _nested(r);
      if (dl != null && dr != null) {
        final db = b is String ? _nested(b) : null;
        return RecordCodec.canonical(_value(db ?? _none, dl, dr, key));
      }
    }
    if (l is num && r is num && _additive.contains(key)) {
      if (b is num) return l + r - b;
      return l > r ? l : r;
    }
    return l;
  }

  static Object? _nested(String s) {
    if (!s.startsWith('{') && !s.startsWith('[')) return null;
    try {
      return jsonDecode(s);
    } on FormatException {
      return null;
    }
  }

  static Map<String, dynamic> _map(Map? b, Map l, Map r) {
    final out = <String, dynamic>{};
    for (final k in <Object?>{...l.keys, ...r.keys}) {
      final name = '$k';
      if (l.containsKey(k) && r.containsKey(k)) {
        Object? old = _none;
        if (b != null) old = b.containsKey(k) ? b[k] : (_additive.contains(name) ? 0 : _none);
        out[name] = _value(old, l[k], r[k], name);
      } else if (b == null || !b.containsKey(k)) {
        out[name] = l.containsKey(k) ? l[k] : r[k];
      }
      // Aks holda bir tomonda o'chirilgan: qaytarilmaydi.
    }
    return out;
  }

  static String _id(Object? v) =>
      v is Map && v[K.id] != null ? 'id:${v[K.id]}' : RecordCodec.canonical(v);

  static List<dynamic> _list(List b, List l, List r) {
    final old = {for (final e in b) _id(e): e};
    final theirs = {for (final e in r) _id(e): e};
    final mine = {for (final e in l) _id(e)};
    final out = <dynamic>[];
    for (final e in l) {
      final k = _id(e);
      if (theirs.containsKey(k)) {
        out.add(_value(old.containsKey(k) ? old[k] : _none, e, theirs[k], ''));
      } else if (!old.containsKey(k)) {
        out.add(e);
      }
    }
    for (final e in r) {
      final k = _id(e);
      if (!mine.contains(k) && !old.containsKey(k)) out.add(e);
    }
    return out;
  }
}
