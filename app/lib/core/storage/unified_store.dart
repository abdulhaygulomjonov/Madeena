import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'original_import.dart';
import 'prefs_store.dart';

/// Yagona saqlash qatlami: asl ilovadagi `S` (`data`) va `localStorage` (`ls`)
/// bilan 1:1 formatda ishlaydi (`{app:'sanalar-va-vazifalar', v:3, u, data:S, ls}`).
/// SQLite `tables_meta`/`table_rows` ishlatilmaydi.
class UnifiedStore {
  final PrefsStore _prefs;
  Map<String, dynamic>? _env;
  bool _loading = false;
  bool _importing = false;
  final _changeCtrl = StreamController<void>.broadcast();
  void Function()? onMutated;

  UnifiedStore(this._prefs);

  Stream<void> get changes => _changeCtrl.stream;
  bool get isLoaded => _env != null;

  static Map<String, dynamic> gNorm(Map<String, dynamic> d) {
    d['dates'] ??= <dynamic>[];
    d['tasks'] ??= <dynamic>[];
    d['daily'] ??= <dynamic>[];
    d['log'] ??= <String, dynamic>{};
    d['blocks'] ??= <dynamic>[];
    d['acts'] ??= <dynamic>[];
    d['bdone'] ??= <String, dynamic>{};
    d['lib'] ??= <dynamic>[];
    d['cats'] = (d['cats'] is List && (d['cats'] as List).isNotEmpty)
        ? d['cats']
        : <dynamic>[
            {'id': 1, 't': 'Zikrlar'}
          ];
    d['tb'] ??= <String, dynamic>{'tags': <dynamic>[], 'tables': <dynamic>[], 'open': 0};
    if (d['tb'] is Map) {
      d['tb']['tags'] ??= <dynamic>[];
      d['tb']['tables'] ??= <dynamic>[];
    }
    d['ttags'] ??= <dynamic>[];
    d['stw'] ??= <dynamic>[];
    d.remove('f40'); // eski "40" bo'limi ma'lumoti butunlay o'chiriladi
    d['sn'] ??= <String, dynamic>{'i': <dynamic>[], 'd': <String, dynamic>{}, 'fz': 0};
    d['zk'] ??= <String, dynamic>{
      'sel': 1,
      'items': [
        {'id': 1, 'n': 'Zikr', 't': 33, 'c': 0, 'r': 0, 'tot': 0}
      ],
      'day': <String, dynamic>{},
    };
    return d;
  }

  Map<String, dynamic> _defaultEnvelope() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return <String, dynamic>{
      'app': 'sanalar-va-vazifalar',
      'v': 3,
      'u': now,
      'data': gNorm(<String, dynamic>{'u': now}),
      'ls': Map<String, dynamic>.from(_prefs.exportAllRaw()),
    };
  }

  Future<Map<String, dynamic>> ensureLoaded() async {
    if (_env != null) return _env!;
    if (_loading) {
      await Future.delayed(const Duration(milliseconds: 50));
      if (_env != null) return _env!;
    }
    _loading = true;
    try {
      final loaded = await loadBackup();
      if (loaded != null) {
        loaded['data'] = gNorm(Map<String, dynamic>.from((loaded['data'] as Map?) ?? {}));
        loaded['ls'] = Map<String, dynamic>.from((loaded['ls'] as Map?) ?? {});
        (loaded['ls'] as Map).remove('tracker-auth'); // PIN asosiy faylda saqlanmaydi
        _env = loaded;
        // Oddiy ochilishda telefondagi yangiroq qiymat eski `ls` bilan bosilmaydi.
        await _syncLsToPrefs(overwrite: _importing);
        _importing = false;
      } else {
        _env = _defaultEnvelope();
      }
    } catch (_) {
      _env = _defaultEnvelope();
    } finally {
      _loading = false;
    }
    await _purgeLegacyF40();
    return _env!;
  }

  /// Olib tashlangan "40" bo'limining telefon va zaxira nusxadagi qoldiqlarini tozalaydi.
  Future<void> _purgeLegacyF40() async {
    const keys = ['tracker-f40c', 'tracker-f40g', 'tracker-f40n', 'tracker-f40p', 'tracker-hov'];
    try {
      final lsMap = ls;
      for (final k in keys) {
        lsMap.remove(k);
        if (_prefs.raw(k) != null) await _prefs.remove(k);
      }
    } catch (_) {}
  }

  Map<String, dynamic> get env => _env ?? _defaultEnvelope();
  Map<String, dynamic> get data => (env['data'] as Map<String, dynamic>);
  Map<String, dynamic> get ls => (env['ls'] as Map<String, dynamic>);

  dynamic getData(String key) => data[key];

  Future<void> setData(String key, dynamic value) async {
    await ensureLoaded();
    data[key] = value;
    await _commit();
  }

  Future<void> mutateData(void Function(Map<String, dynamic> data) fn) async {
    await ensureLoaded();
    fn(data);
    await _commit();
  }

  String? getLs(String key) {
    final v = ls[key];
    if (v != null) return v.toString();
    return _prefs.getString(key);
  }

  Future<void> setLs(String key, String? value) async {
    await ensureLoaded();
    if (value == null) {
      ls.remove(key);
      await _prefs.remove(key);
    } else {
      ls[key] = value;
      await _prefs.setString(key, value);
    }
    await _commit();
  }

  Future<void> replaceEnvelope(Map<String, dynamic> nextEnv) async {
    nextEnv['data'] = gNorm(Map<String, dynamic>.from((nextEnv['data'] as Map?) ?? {}));
    nextEnv['ls'] = Map<String, dynamic>.from((nextEnv['ls'] as Map?) ?? {});
    _env = nextEnv;
    await saveWork(_env!);
    await _syncLsToPrefs();
    _changeCtrl.add(null);
  }

  /// Ekranda tahrirlangan nusxa (jadvallar): saqlanadi va Drive'ga yuborishga belgilanadi.
  /// `replaceEnvelope` faqat tashqaridan kelgan (Drive) nusxa uchun.
  Future<void> saveEdited(Map<String, dynamic> edited) async {
    _env = edited;
    await _commit();
  }

  Future<void> reloadFromDisk() async {
    _env = null;
    _importing = true;
    await ensureLoaded();
    _changeCtrl.add(null);
  }

  /// `data` dan tashqaridagi o'zgarishni (fokus, profil...) sinxronga belgilaydi.
  Future<void> touch() async {
    await ensureLoaded();
    await _commit();
  }

  Future<void> _commit() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    env['u'] = now;
    data['u'] = now;
    await saveWork(env);
    await _prefs.setString('g-d', '1');
    _changeCtrl.add(null);
    onMutated?.call();
  }

  Future<void> _syncLsToPrefs({bool overwrite = true}) async {
    const syncKeys = [
      'tracker-prefs',
      'nd-shop',
      'nd-char',
      'nd-v1',
      'ast-on',
      'ast-apps',
      'ast-pos',
      'tb-sort',
      'tb-asc',
    ];
    for (final k in syncKeys) {
      final v = ls[k];
      if (v != null && (overwrite || _prefs.raw(k) == null)) {
        await _prefs.setString(k, v is String ? v : jsonEncode(v));
      }
    }
  }
}

final unifiedStoreProvider = Provider<UnifiedStore>((ref) {
  return UnifiedStore(ref.watch(prefsStoreProvider));
});
