import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Exact replica of `P` in `block-01.js` stored under `tracker-prefs`.
class UserPrefs {
  final String theme; // 'auto' | 'light' | 'dark'
  final bool sound;
  final bool vibe;
  final bool gsync;
  final String dk; // dark start HH:mm, default '19:00'
  final String lt; // light start HH:mm, default '06:00'

  const UserPrefs({
    this.theme = 'auto',
    this.sound = true,
    this.vibe = true,
    this.gsync = true,
    this.dk = '19:00',
    this.lt = '06:00',
  });

  factory UserPrefs.fromJson(Map<String, dynamic> json) {
    return UserPrefs(
      theme: (json['theme'] as String?) ?? 'auto',
      sound: (json['sound'] as bool?) ?? true,
      vibe: (json['vibe'] as bool?) ?? true,
      gsync: (json['gsync'] as bool?) ?? true,
      dk: (json['dk'] as String?) ?? '19:00',
      lt: (json['lt'] as String?) ?? '06:00',
    );
  }

  Map<String, dynamic> toJson() => {
        'theme': theme,
        'sound': sound,
        'vibe': vibe,
        'gsync': gsync,
        'dk': dk,
        'lt': lt,
      };

  UserPrefs copyWith({
    String? theme,
    bool? sound,
    bool? vibe,
    bool? gsync,
    String? dk,
    String? lt,
  }) {
    return UserPrefs(
      theme: theme ?? this.theme,
      sound: sound ?? this.sound,
      vibe: vibe ?? this.vibe,
      gsync: gsync ?? this.gsync,
      dk: dk ?? this.dk,
      lt: lt ?? this.lt,
    );
  }
}

class PrefsKeys {
  PrefsKeys._();
  static const String prefs = 'tracker-prefs';
  static const String navTab = 'tracker-nav';
  static const String navApp = 'tracker-app';
  static const String navTr = 'tracker-tr';
  static const String noAuth = 'tracker-noauth';
  static const String gridZoom = 'sanalar-gz';
  static const String ndChar = 'nd-char';
  static const String ndV1 = 'nd-v1';
  static const String gEmail = 'g-email';
  static const String gName = 'g-name';
  static const String gCname = 'g-cname';
  static const String pName = 'profile-name';
  static const String pSurname = 'profile-surname';
  static const String pAvatar = 'profile-avatar';
  static const String gDriveMeta = 'g-d';
  static const String f40c = 'tracker-f40c';
  static const String f40g = 'tracker-f40g';
  static const String f40n = 'tracker-f40n';
  static const String f40p = 'tracker-f40p';
  static const String hov = 'tracker-hov';
  static const String legacyMigrated = 'flutter-legacy-migrated';
}

class PrefsStore {
  final SharedPreferences _sp;
  PrefsStore(this._sp);

  /// Qiymat yozilganda yoki o'chirilganda chaqiriladi (darhol sinxron uchun).
  void Function(String key)? onChanged;

  Future<bool> _notify(Future<bool> write, String key) async {
    final ok = await write;
    onChanged?.call(key);
    return ok;
  }

  UserPrefs loadPrefs() {
    final raw = _sp.getString(PrefsKeys.prefs);
    if (raw == null || raw.isEmpty) return const UserPrefs();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return UserPrefs.fromJson(map);
    } catch (_) {
      return const UserPrefs();
    }
  }

  Future<void> savePrefs(UserPrefs prefs) async {
    await setString(PrefsKeys.prefs, jsonEncode(prefs.toJson()));
  }

  String? getString(String key) => _sp.getString(key);
  Future<bool> setString(String key, String value) => _notify(_sp.setString(key, value), key);
  bool getBool(String key, {bool defaultValue = false}) =>
      _sp.getBool(key) ?? defaultValue;
  Future<bool> setBool(String key, bool value) => _notify(_sp.setBool(key, value), key);
  double getDouble(String key, {double defaultValue = 1.0}) =>
      _sp.getDouble(key) ?? defaultValue;
  Future<bool> setDouble(String key, double value) => _notify(_sp.setDouble(key, value), key);
  Future<bool> remove(String key) => _notify(_sp.remove(key), key);

  Set<String> get keys => _sp.getKeys();
  Object? raw(String key) => _sp.get(key);

  /// `raw()` dan olingan qiymatni o'z turi bilan qaytarib yozadi.
  Future<void> setRaw(String key, Object? value) async {
    if (value is String) {
      await _sp.setString(key, value);
    } else if (value is bool) {
      await _sp.setBool(key, value);
    } else if (value is int) {
      await _sp.setInt(key, value);
    } else if (value is double) {
      await _sp.setDouble(key, value);
    } else if (value is List) {
      await _sp.setStringList(key, value.map((e) => '$e').toList());
    }
  }

  Map<String, String> exportAllRaw() {
    final out = <String, String>{};
    for (final k in _sp.getKeys()) {
      final v = _sp.get(k);
      if (v != null) out[k] = v.toString();
    }
    return out;
  }
}

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main()');
});

final prefsStoreProvider = Provider<PrefsStore>((ref) {
  return PrefsStore(ref.watch(sharedPreferencesProvider));
});

class PrefsNotifier extends StateNotifier<UserPrefs> {
  final PrefsStore _store;
  PrefsNotifier(this._store) : super(_store.loadPrefs());

  Future<void> update(UserPrefs next) async {
    state = next;
    await _store.savePrefs(next);
  }

  Future<void> setTheme(String theme) => update(state.copyWith(theme: theme));
  Future<void> setSound(bool sound) => update(state.copyWith(sound: sound));
  Future<void> setVibe(bool vibe) => update(state.copyWith(vibe: vibe));
  Future<void> setGsync(bool gsync) => update(state.copyWith(gsync: gsync));
  Future<void> setAutoTimes(String dk, String lt) =>
      update(state.copyWith(dk: dk, lt: lt));
}

final prefsProvider = StateNotifierProvider<PrefsNotifier, UserPrefs>((ref) {
  return PrefsNotifier(ref.watch(prefsStoreProvider));
});
