import '../models/keys.dart';
import '../app_log.dart';
import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'original_import.dart';
import 'prefs_store.dart';

/// Yagona saqlash qatlami: asl ilovadagi `S` (`data`) va `localStorage` (`ls`)
/// bilan 1:1 formatda ishlaydi (`{app:'sanalar-va-vazifalar', v:3, u, data:S, ls}`).
/// Asosiy ma'lumot SQLite'da emas, JSON faylda saqlanadi.
class UnifiedStore {
  final PrefsStore _prefs;
  Map<String, Object?>? _env;
  Future<Map<String, Object?>>? _loadFuture;
  final Future<Map<String, Object?>?> Function() _backupLoader;
  bool _importing = false;
  final _changeCtrl = StreamController<void>.broadcast();
  void Function()? onMutated;

  UnifiedStore(
    this._prefs, {
    Future<Map<String, Object?>?> Function()? backupLoader,
  }) : _backupLoader = backupLoader ?? loadBackup;

  Stream<void> get changes => _changeCtrl.stream;

  /// Lokal baza buzilib, eski yoki bo'sh holat ochilgan. Bulut bilan qayta
  /// solishtirilmaguncha o'chirish va ustidan yozish yuborilmaydi.
  static const recoveredKey = 'g-recovered';
  static const noticeKey = 'g-recovered-notice';

  /// Ochiq tahrirlash oynalari soni: shu paytda bulut o'zgarishi qo'llanmaydi.
  int editing = 0;
  bool get isLoaded => _env != null;

  static Map<String, Object?> gNorm(Map<String, Object?> d) {
    d[K.dates] ??= <Object?>[];
    d[K.tasks] ??= <Object?>[];
    d[K.daily] ??= <Object?>[];
    d[K.log] ??= <String, Object?>{};
    d[K.blocks] ??= <Object?>[];
    d[K.acts] ??= <Object?>[];
    d[K.bdone] ??= <String, Object?>{};
    d[K.lib] ??= <Object?>[];
    d[K.cats] = (d[K.cats] is List && (d[K.cats] as List).isNotEmpty)
        ? d[K.cats]
        : <Object?>[
            {K.id: 1, K.t: 'Zikrlar'}
          ];
    d[K.tb] ??= <String, Object?>{K.tags: <Object?>[], K.tables: <Object?>[], K.open: 0};
    if (d[K.tb] is Map) {
      final tb = d[K.tb] as Map;
      tb[K.tags] ??= <Object?>[];
      tb[K.tables] ??= <Object?>[];
    }
    d[K.ttags] ??= <Object?>[];
    d[K.stw] ??= <Object?>[];
    d.remove('f40'); // eski "40" bo'limi ma'lumoti butunlay o'chiriladi
    d[K.sn] ??= <String, Object?>{K.i: <Object?>[], K.d: <String, Object?>{}, K.fz: 0};
    d[K.zk] ??= <String, Object?>{
      K.sel: 1,
      K.items: [
        {K.id: 1, K.n: 'Zikr', K.t: 33, K.c: 0, K.r: 0, K.tot: 0}
      ],
      K.day: <String, Object?>{},
    };
    return d;
  }

  Map<String, Object?> _defaultEnvelope() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return <String, Object?>{
      K.app: 'sanalar-va-vazifalar',
      K.v: 3,
      K.u: now,
      K.data: gNorm(<String, Object?>{K.u: now}),
      K.ls: Map<String, Object?>.from(_prefs.exportAllRaw()),
    };
  }

  /// Birinchi yuklashni yagona Future orqali boshqaradi. Bir vaqtdagi barcha
  /// chaqiruvchilar aynan shu Future natijasini kutadi; vaqtga asoslangan
  /// polling ishlatilmaydi.
  Future<Map<String, Object?>> ensureLoaded() {
    // Tekshirish tartibi muhim: _env yuklash/sinxronlash tugashidan oldin
    // tayinlanishi mumkin, shuning uchun avval davom etayotgan Future kutiladi.
    final inFlight = _loadFuture;
    if (inFlight != null) return inFlight;

    final current = _env;
    if (current != null) return Future<Map<String, Object?>>.value(current);

    late final Future<Map<String, Object?>> load;
    load = _loadFromDisk().whenComplete(() {
      if (identical(_loadFuture, load)) _loadFuture = null;
    });
    _loadFuture = load;
    return load;
  }

  Future<Map<String, Object?>> _loadFromDisk() async {
    try {
      final loaded = await _backupLoader();
      if (loaded != null) {
        if (loaded.remove(kRecoveredMark) == true) {
          await _prefs.setString(recoveredKey, '1'); await _prefs.setString(noticeKey, '1');
        }
        loaded[K.data] = gNorm(
          Map<String, Object?>.from((loaded[K.data] as Map?) ?? {}),
        );
        final lsMap = Map<String, Object?>.from((loaded[K.ls] as Map?) ?? {});
        lsMap.remove('tracker-auth'); // PIN asosiy faylda saqlanmaydi
        loaded[K.ls] = lsMap;
        _env = loaded;
        // Oddiy ochilishda telefondagi yangiroq qiymat eski `ls` bilan bosilmaydi.
        await _syncLsToPrefs(overwrite: _importing);
      } else {
        _env = _defaultEnvelope();
      }
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'unified_store');
      // Bo'sh holat keyingi saqlashda faylni bosishi mumkin: avval nusxa olamiz.
      await preserveWork();
      await _prefs.setString(recoveredKey, '1'); await _prefs.setString(noticeKey, '1');
      // Saqlangan fayl o'qilmasa ham ilova ochilishi kerak; keyingi chaqiruv
      // yangi urinish qilishi uchun Future yakunlangach _loadFuture tozalanadi.
      _env = _defaultEnvelope();
    }

    _importing = false;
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
    } catch (err, stack) { AppLog.error(err, stack); }
  }

  /// Yuklanmagan holatda faqat o'qiladigan vaqtinchalik konvert qaytadi:
  /// unga yozish jimgina yo'qolmasdan `UnsupportedError` beradi.
  Map<String, Object?> get env => _env ?? _readOnlyPlaceholder();

  Map<String, Object?> _readOnlyPlaceholder() {
    final e = _defaultEnvelope();
    e[K.data] = UnmodifiableMapView<String, Object?>(e[K.data] as Map<String, Object?>);
    e[K.ls] = UnmodifiableMapView<String, Object?>(e[K.ls] as Map<String, Object?>);
    return UnmodifiableMapView<String, Object?>(e);
  }
  Map<String, Object?> get data => (env[K.data] as Map<String, Object?>);
  Map<String, Object?> get ls => (env[K.ls] as Map<String, Object?>);

  Object? getData(String key) => data[key];

  Future<void> setData(String key, Object? value) async {
    await ensureLoaded();
    data[key] = value;
    await _commit();
  }

  Future<void> mutateData(void Function(Map<String, Object?> data) fn) async {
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

  Future<void> replaceEnvelope(Map<String, Object?> nextEnv) async {
    nextEnv[K.data] = gNorm(Map<String, Object?>.from((nextEnv[K.data] as Map?) ?? {}));
    nextEnv[K.ls] = Map<String, Object?>.from((nextEnv[K.ls] as Map?) ?? {});
    _env = nextEnv;
    await saveWork(_env!);
    await _syncLsToPrefs();
    _changeCtrl.add(null);
  }

  /// Ekranda tahrirlangan nusxa (jadvallar): saqlanadi va bulutga yuborishga belgilanadi.
  /// `replaceEnvelope` faqat tashqaridan kelgan (bulut) nusxa uchun.
  Future<void> saveEdited(Map<String, Object?> edited) async {
    _env = edited;
    await _commit();
  }

  Future<void> reloadFromDisk() async {
    final pending = _loadFuture;
    if (pending != null) await pending;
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
    env[K.u] = now;
    data[K.u] = now;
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
        final text = v is String ? v : jsonEncode(v);
        // Bir xil qiymatni qayta yozish onChanged orqali yangi sinxronni boshlaydi.
        if (_prefs.raw(k) != text) await _prefs.setString(k, text);
      }
    }
  }
}

final unifiedStoreProvider = Provider<UnifiedStore>((ref) {
  return UnifiedStore(ref.watch(prefsStoreProvider));
});
