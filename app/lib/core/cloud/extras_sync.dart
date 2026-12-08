import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import '../native_bridge/native_channel.dart';
import '../storage/prefs_store.dart';

/// `data`/`ls` dan tashqarida turadigan hamma narsa: fokus, zikr, profil (rasm bilan),
/// sozlamalar va Android tomonidagi sozlamalar. Drive nusxasida `x` kaliti ostida saqlanadi.
/// PIN hech qachon yuborilmaydi.
class ExtrasSync {
  final NativeChannel _native;
  final PrefsStore _prefs;

  /// Qaysi kalitlar yuborilmasligini `DriveSyncService.gSkip` belgilaydi.
  final bool Function(String key) _skip;

  ExtrasSync(this._native, this._prefs, this._skip);

  /// Faqat shu telefonga tegishli kalitlar.
  static const _local = {
    PrefsKeys.pAvatar, // fayl yo'li; rasmning o'zi alohida yuboriladi
    PrefsKeys.navTab,
    PrefsKeys.navApp,
    PrefsKeys.navTr,
    PrefsKeys.permGate,
  };

  bool _synced(String k) => !_local.contains(k) && !_skip(k);

  Future<Map<String, dynamic>> snapshot() async {
    final prefs = <String, dynamic>{};
    final keys = _prefs.keys.where(_synced).toList()..sort();
    for (final k in keys) {
      final v = _prefs.raw(k);
      if (v != null) prefs[k] = v;
    }
    return {
      'prefs': prefs,
      'avatar': await _readAvatar(),
      'native': await _readNative(),
    };
  }

  static String fingerprint(Object? snapshot) =>
      sha256.convert(utf8.encode(jsonEncode(snapshot))).toString();

  Future<void> restore(Map<String, dynamic> x) async {
    final prefs = x['prefs'];
    if (prefs is Map) {
      for (final e in prefs.entries) {
        final k = '${e.key}';
        if (_synced(k)) await _prefs.setRaw(k, _withoutRunningTimer(k, e.value));
      }
    }
    if (x.containsKey('avatar')) await _writeAvatar(x['avatar']);
    final n = x['native'];
    if (n is Map) await _writeNative(n);
  }

  /// Boshqa telefonda yurib turgan fokus taymeri bu yerda davom etmasin.
  Object? _withoutRunningTimer(String key, Object? value) {
    if (key != PrefsKeys.ndV1 || value is! String) return value;
    try {
      final m = jsonDecode(value) as Map<String, dynamic>;
      m['run'] = null;
      return jsonEncode(m);
    } catch (_) {
      return value;
    }
  }

  Future<Map<String, dynamic>?> _readAvatar() async {
    final path = _prefs.getString(PrefsKeys.pAvatar) ?? '';
    if (path.isEmpty) return null;
    final f = File(path);
    if (!await f.exists()) return null;
    final dot = path.lastIndexOf('.');
    return {
      'ext': dot >= 0 && path.length - dot <= 5 ? path.substring(dot) : '.jpg',
      'b64': base64Encode(await f.readAsBytes()),
    };
  }

  Future<void> _writeAvatar(Object? avatar) async {
    final old = _prefs.getString(PrefsKeys.pAvatar) ?? '';
    if (avatar is! Map) {
      await _prefs.remove(PrefsKeys.pAvatar);
    } else {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/profile');
      await dir.create(recursive: true);
      var ext = '${avatar['ext']}';
      if (!RegExp(r'^\.[A-Za-z0-9]{1,4}$').hasMatch(ext)) ext = '.jpg';
      final dest = File('${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}$ext');
      await dest.writeAsBytes(base64Decode('${avatar['b64']}'), flush: true);
      await _prefs.setString(PrefsKeys.pAvatar, dest.path);
    }
    if (old.isNotEmpty && old != _prefs.getString(PrefsKeys.pAvatar)) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
  }

  Future<Map<String, dynamic>> _readNative() async {
    final out = <String, dynamic>{
      'keep': await _native.getKeep(),
      'lockScr': await _native.getLockScr(),
    };
    try {
      final snd = jsonDecode(await _native.soundInfo() ?? '') as Map<String, dynamic>;
      if (snd['vol'] is num) out['vol'] = snd['vol'];
    } catch (_) {}
    try {
      final a = jsonDecode(await _native.astGet()) as Map<String, dynamic>;
      if (a['init'] == 1) {
        out['ast'] = {'on': a['on'], 'side': a['side'], 'y': a['y'], 'fav': a['fav']};
      }
    } catch (_) {}
    return out;
  }

  Future<void> _writeNative(Map<dynamic, dynamic> n) async {
    if (n['keep'] is bool) await _native.setKeep(n['keep'] as bool);
    if (n['lockScr'] is bool) await _native.setLockScr(n['lockScr'] as bool);
    if (n['vol'] is num) await _native.soundCfg(jsonEncode({'vol': n['vol']}));
    if (n['ast'] is Map) await _native.astSet(jsonEncode(n['ast']));
  }
}
