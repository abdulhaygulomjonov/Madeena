import '../models/keys.dart';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../app_log.dart';
import '../native_bridge/native_channel.dart';
import '../storage/prefs_store.dart';

/// `data`/`ls` dan tashqarida turadigan hamma narsa: fokus, zikr, profil (rasm bilan),
/// sozlamalar va Android tomonidagi sozlamalar. Snapshot'da `x` kaliti ostida turadi.
/// PIN hech qachon yuborilmaydi.
///
/// Profil rasmi qat'iy 850 KB limitcha: undan katta rasm yuborilmaydi (yo'qotish himoyasi).
class ExtrasSync {
  final NativeChannel _native;
  final PrefsStore _prefs;

  /// Qaysi kalitlar yuborilmasligini `AccountSyncService.gSkip` belgilaydi.
  final bool Function(String key) _skip;

  ExtrasSync(this._native, this._prefs, this._skip);

  /// Profil rasmi uchun qat'iy yuqori chegara (bayt).
  /// Base64 ~33% kattaroq bo'ladi; 850 KB raw → ~1.13 MB string (Firestore hujjat limitcha xavfsiz).
  static const int maxAvatarBytes = 850 * 1024;

  /// Faqat shu telefonga tegishli kalitlar.
  static const _local = {
    PrefsKeys.pAvatar, // fayl yo'li; rasmning o'zi alohida yuboriladi
    PrefsKeys.navTab,
    PrefsKeys.navApp,
    PrefsKeys.navTr,
  };

  bool _synced(String k) => !_local.contains(k) && !_skip(k);

  Future<Map<String, Object?>> snapshot() async {
    final prefs = <String, Object?>{};
    final keys = _prefs.keys.where(_synced).toList()..sort();
    for (final k in keys) {
      final v = _prefs.raw(k);
      if (v != null) prefs[k] = v;
    }
    return {
      K.prefs: prefs,
      K.avatar: await _readAvatar(),
      K.native: await _readNative(),
    };
  }

  static String fingerprint(Object? snapshot) =>
      sha256.convert(utf8.encode(jsonEncode(snapshot))).toString();

  Future<void> restore(Map<String, Object?> x) async {
    final prefs = x[K.prefs];
    if (prefs is Map) {
      for (final e in prefs.entries) {
        final k = '${e.key}';
        if (_synced(k)) await _prefs.setRaw(k, _withoutRunningTimer(k, e.value));
      }
    }
    if (x.containsKey('avatar')) await _writeAvatar(x[K.avatar]);
    final n = x[K.native];
    if (n is Map) await _writeNative(n);
  }

  /// Boshqa telefonda yurib turgan fokus taymeri bu yerda davom etmasin.
  Object? _withoutRunningTimer(String key, Object? value) {
    if (key != PrefsKeys.ndV1 || value is! String) return value;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map) return value;
      final m = Map<String, Object?>.from(decoded);
      m[K.run] = null;
      return jsonEncode(m);
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'extras_sync');
      return value;
    }
  }

  // Rasm o'zgarmaguncha base64 qayta hisoblanmaydi (fayl yo'li + hajmi + o'zgargan vaqti bo'yicha).
  String? _avatarKey;
  Map<String, Object?>? _avatarCache;

  Future<Map<String, Object?>?> _readAvatar() async {
    final path = _prefs.getString(PrefsKeys.pAvatar) ?? '';
    if (path.isEmpty) return null;
    final f = File(path);
    final st = await f.stat();
    if (st.type == FileSystemEntityType.notFound) return null;

    // Qat'iy himoya: 850 KB dan katta rasm hech qachon bulutga yuborilmaydi.
    if (st.size > maxAvatarBytes) {
      AppLog.error(
        StateError('Profil rasmi ${st.size} bayt (> ${maxAvatarBytes}). Yuborilmadi.'),
        StackTrace.current,
        'extras_sync.avatar_skip',
      );
      return null;
    }

    final key = '$path|${st.size}|${st.modified.millisecondsSinceEpoch}';
    if (key == _avatarKey && _avatarCache != null) return _avatarCache;
    final dot = path.lastIndexOf('.');
    final out = <String, Object?>{
      K.ext: dot >= 0 && path.length - dot <= 5 ? path.substring(dot) : '.jpg',
      K.b64: base64Encode(await f.readAsBytes()),
    };
    _avatarKey = key;
    _avatarCache = out;
    return out;
  }

  Future<void> _writeAvatar(Object? avatar) async {
    final old = _prefs.getString(PrefsKeys.pAvatar) ?? '';
    if (avatar is! Map || avatar[K.b64] == null) {
      await _prefs.remove(PrefsKeys.pAvatar);
    } else {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/profile');
      await dir.create(recursive: true);
      var ext = '${avatar[K.ext]}';
      if (!RegExp(r'^\.[A-Za-z0-9]{1,4}$').hasMatch(ext)) ext = '.jpg';
      final dest = File('${dir.path}/avatar_${DateTime.now().millisecondsSinceEpoch}$ext');
      final bytes = base64Decode('${avatar[K.b64]}');
      // Qabul qilishda ham limitcha: juda katta base64 ni diskka yozmaymiz.
      if (bytes.length > maxAvatarBytes) {
        AppLog.error(
          StateError('Kelgan profil rasmi ${bytes.length} bayt (> $maxAvatarBytes). Yozilmadi.'),
          StackTrace.current,
          'extras_sync.avatar_reject',
        );
        return;
      }
      await dest.writeAsBytes(bytes, flush: true);
      await _prefs.setString(PrefsKeys.pAvatar, dest.path);
    }
    if (old.isNotEmpty && old != _prefs.getString(PrefsKeys.pAvatar)) {
      try {
        await File(old).delete();
      } catch (err, stack) {
        AppLog.error(err, stack);
      }
    }
  }

  Future<Map<String, Object?>> _readNative() async {
    final out = <String, Object?>{
      K.keep: await _native.getKeep(),
      K.lockScr: await _native.getLockScr(),
    };
    try {
      final decodedAst = jsonDecode(await _native.astGet());
      if (decodedAst is! Map) return out;
      final a = Map<String, Object?>.from(decodedAst);
      if (a[K.init] == 1) {
        out[K.ast] = {K.on: a[K.on], K.side: a[K.side], K.y: a[K.y], K.fav: a[K.fav]};
      }
    } catch (err, stack) {
      AppLog.error(err, stack);
    }
    return out;
  }

  Future<void> _writeNative(Map<Object?, Object?> n) async {
    if (n[K.keep] is bool) await _native.setKeep(n[K.keep] as bool);
    if (n[K.lockScr] is bool) await _native.setLockScr(n[K.lockScr] as bool);
    if (n[K.ast] is Map) await _native.astSet(jsonEncode(n[K.ast]));
  }
}
