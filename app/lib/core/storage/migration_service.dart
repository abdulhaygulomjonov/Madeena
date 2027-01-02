import '../models/keys.dart';
import '../app_log.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../cloud/account_sync.dart';
import '../cloud/extras_sync.dart';
import '../native_bridge/native_channel.dart';
import 'app_db.dart';
import 'original_import.dart';
import 'prefs_store.dart';
import 'unified_store.dart';

/// Handles 1:1 compatible data migration from:
/// 1. Google Drive `appDataFolder` JSON snapshot (`v:3` format)
/// 2. User-exported JSON file (`{app, v:3, u, data, ls, x}` and legacy `{v:2, ts, ls}`)
class MigrationService {
  final AppDb _db;
  final PrefsStore _prefs;
  final UnifiedStore _store;
  final NativeChannel _native;
  late final ExtrasSync _extras = ExtrasSync(_native, _prefs, AccountSyncService.gSkip);

  MigrationService(this._db, this._prefs, this._store, this._native);

  static bool _isSensitiveOrLocalKey(String k) {
    if (k == 'tracker-auth' || k == PrefsKeys.gEmail || k == PrefsKeys.gName || k == PrefsKeys.gCname) {
      return true;
    }
    return AccountSyncService.gSkip(k);
  }

  /// Imports `{app, v:3, u, data, ls, x}` or legacy `{v:2, ts, ls}` JSON into `UnifiedStore`, `PrefsStore`, and `ExtrasSync`.
  Future<int> importSnapshotJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid snapshot format');
    }

    final hasV3Data = decoded[K.data] is Map;
    final hasLs = decoded[K.ls] is Map;
    if (!hasV3Data && !hasLs && decoded.isEmpty) {
      throw const FormatException('Invalid snapshot format');
    }

    if (hasV3Data) {
      final rawData = Map<String, Object?>.from(decoded[K.data] as Map);
      if (rawData[K.tb] is! Map || (rawData[K.tb] as Map)[K.tables] is! List) {
        throw const FormatException('Faylda data.tb.tables yo\'q: yaroqli zaxira emas');
      }
    }

    // Mavjud ma'lumotlarni tiklashdan oldin zaxira nusxasini saqlab qolamiz.
    await preserveWork();

    // Joriy PIN xeshi hech qachon import orqali o'zgarmasin.
    final curPin = _prefs.getString('tracker-auth');
    int importedCount = 0;

    if (hasV3Data) {
      final rawData = UnifiedStore.gNorm(Map<String, Object?>.from(decoded[K.data] as Map));
      final rawLs = decoded[K.ls] is Map
          ? Map<String, Object?>.from(decoded[K.ls] as Map)
          : <String, Object?>{};
      final filteredLs = <String, Object?>{};
      for (final e in rawLs.entries) {
        if (!_isSensitiveOrLocalKey(e.key) && e.value != null) {
          filteredLs[e.key] = e.value;
          importedCount++;
        }
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final nextEnv = <String, Object?>{
        K.app: decoded[K.app]?.toString() ?? 'sanalar-va-vazifalar',
        K.v: 3,
        K.u: now,
        K.data: rawData,
        K.ls: filteredLs,
      };
      await _store.replaceEnvelope(nextEnv);
      importedCount++;

      if (decoded[K.x] is Map) {
        final rawX = Map<String, Object?>.from(decoded[K.x] as Map);
        if (rawX[K.prefs] is Map) {
          final xPrefs = Map<String, Object?>.from(rawX[K.prefs] as Map);
          xPrefs.removeWhere((k, _) => _isSensitiveOrLocalKey(k.toString()));
          rawX[K.prefs] = xPrefs;
        }
        await _extras.restore(rawX);
        importedCount++;
      }
    } else {
      // Eski {v: 2, ts, ls} yoki tekis {key: val} formati: mavjud jadvallarni bo'shatmaydi.
      await _store.ensureLoaded();
      final Map<String, Object?> kv = hasLs
          ? Map<String, Object?>.from(decoded[K.ls] as Map)
          : decoded;

      for (final entry in kv.entries) {
        final k = entry.key;
        final v = entry.value;
        if (v == null || _isSensitiveOrLocalKey(k)) continue;
        final strVal = v is String ? v : jsonEncode(v);

        if (k == PrefsKeys.prefs) {
          try {
            final p = UserPrefs.fromJson(jsonDecode(strVal) as Map<String, Object?>);
            await _prefs.savePrefs(p);
            _store.ls[k] = strVal;
            importedCount++;
          } catch (err, stack) {
            AppLog.error(err, stack, 'migration_service');
          }
        } else if (k == 'tracker-s') {
          try {
            final parsed = jsonDecode(strVal);
            if (parsed is Map && parsed[K.tb] is Map && (parsed[K.tb] as Map)[K.tables] is List) {
              await _store.mutateData((d) {
                final norm = UnifiedStore.gNorm(Map<String, Object?>.from(parsed));
                d.clear();
                d.addAll(norm);
              });
              importedCount++;
            }
          } catch (err, stack) {
            AppLog.error(err, stack, 'migration_service');
          }
        } else if (k.startsWith('tracker-') ||
            k == PrefsKeys.gridZoom ||
            k == PrefsKeys.ndChar ||
            k == PrefsKeys.ndV1 ||
            k == 'nd-shop' ||
            k == 'nd-theme') {
          await _prefs.setString(k, strVal);
          _store.ls[k] = strVal;
          await _db.putBlob(k, strVal);
          importedCount++;
        } else {
          _store.ls[k] = strVal;
          await _db.putBlob(k, strVal);
          importedCount++;
        }
      }
    }

    if (curPin != null && curPin.isNotEmpty) {
      await _prefs.setString('tracker-auth', curPin);
    }

    // Import mahalliy o'zgarish sifatida belgilanadi (yangi u, g-d = 1),
    // toki bulutdagi nusxa uni jimgina bosib ketmasin.
    await _store.touch();
    return importedCount;
  }

  /// Exports current state in `{app, v:3, u, data, ls, x}` JSON format.
  /// Filters out PIN hash, `g-*` keys, and email via `AccountSyncService.gSkip`.
  Future<String> exportSnapshotJson() async {
    final env = await _store.ensureLoaded();
    final ls = <String, Object?>{};
    for (final e in _store.ls.entries) {
      if (!_isSensitiveOrLocalKey(e.key)) {
        ls[e.key] = _prefs.raw(e.key) ?? e.value;
      }
    }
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
      if (!ls.containsKey(k) && !_isSensitiveOrLocalKey(k)) {
        final v = _prefs.raw(k);
        if (v != null) ls[k] = v;
      }
    }
    final u = (env[K.u] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    final x = await _extras.snapshot();
    return jsonEncode({
      K.app: 'sanalar-va-vazifalar',
      K.v: 3,
      K.u: u,
      K.data: env[K.data],
      K.ls: ls,
      K.x: x,
    });
  }

}

final migrationServiceProvider = Provider<MigrationService>((ref) {
  return MigrationService(
    ref.watch(appDbProvider),
    ref.watch(prefsStoreProvider),
    ref.watch(unifiedStoreProvider),
    ref.watch(nativeChannelProvider),
  );
});
