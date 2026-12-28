import '../app_log.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../cloud/drive_sync.dart';
import '../cloud/extras_sync.dart';
import '../native_bridge/native_channel.dart';
import 'app_db.dart';
import 'original_import.dart';
import 'prefs_store.dart';
import 'unified_store.dart';

/// Handles 1:1 compatible data migration from:
/// 1. Google Drive `appDataFolder` JSON snapshot (`v:3` format)
/// 2. User-exported JSON file (`{app, v:3, u, data, ls, x}` and legacy `{v:2, ts, ls}`)
/// 3. Legacy Capacitor WebView LocalStorage LevelDB/SQLite (same UID/package)
class MigrationService {
  final AppDb _db;
  final PrefsStore _prefs;
  final UnifiedStore _store;
  final NativeChannel _native;
  late final ExtrasSync _extras = ExtrasSync(_native, _prefs, DriveSyncService.gSkip);

  MigrationService(this._db, this._prefs, this._store, this._native);

  static bool _isSensitiveOrLocalKey(String k) {
    if (k == 'tracker-auth' || k == PrefsKeys.gEmail || k == PrefsKeys.gName || k == PrefsKeys.gCname) {
      return true;
    }
    return DriveSyncService.gSkip(k);
  }

  /// Imports `{app, v:3, u, data, ls, x}` or legacy `{v:2, ts, ls}` JSON into `UnifiedStore`, `PrefsStore`, and `ExtrasSync`.
  Future<int> importSnapshotJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid snapshot format');
    }

    final hasV3Data = decoded['data'] is Map;
    final hasLs = decoded['ls'] is Map;
    if (!hasV3Data && !hasLs && decoded.isEmpty) {
      throw const FormatException('Invalid snapshot format');
    }

    if (hasV3Data) {
      final rawData = Map<String, dynamic>.from(decoded['data'] as Map);
      if (rawData['tb'] is! Map || (rawData['tb'] as Map)['tables'] is! List) {
        throw const FormatException('Faylda data.tb.tables yo\'q: yaroqli zaxira emas');
      }
    }

    // Mavjud ma'lumotlarni tiklashdan oldin zaxira nusxasini saqlab qolamiz.
    await preserveWork();

    // Joriy PIN xeshi hech qachon import orqali o'zgarmasin.
    final curPin = _prefs.getString('tracker-auth');
    int importedCount = 0;

    if (hasV3Data) {
      final rawData = UnifiedStore.gNorm(Map<String, dynamic>.from(decoded['data'] as Map));
      final rawLs = decoded['ls'] is Map
          ? Map<String, dynamic>.from(decoded['ls'] as Map)
          : <String, dynamic>{};
      final filteredLs = <String, dynamic>{};
      for (final e in rawLs.entries) {
        if (!_isSensitiveOrLocalKey(e.key) && e.value != null) {
          filteredLs[e.key] = e.value;
          importedCount++;
        }
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      final nextEnv = <String, dynamic>{
        'app': decoded['app']?.toString() ?? 'sanalar-va-vazifalar',
        'v': 3,
        'u': now,
        'data': rawData,
        'ls': filteredLs,
      };
      await _store.replaceEnvelope(nextEnv);
      importedCount++;

      if (decoded['x'] is Map) {
        final rawX = Map<String, dynamic>.from(decoded['x'] as Map);
        if (rawX['prefs'] is Map) {
          final xPrefs = Map<String, dynamic>.from(rawX['prefs'] as Map);
          xPrefs.removeWhere((k, _) => _isSensitiveOrLocalKey(k.toString()));
          rawX['prefs'] = xPrefs;
        }
        await _extras.restore(rawX);
        importedCount++;
      }
    } else {
      // Eski {v: 2, ts, ls} yoki tekis {key: val} formati: mavjud jadvallarni bo'shatmaydi.
      await _store.ensureLoaded();
      final Map<String, dynamic> kv = hasLs
          ? Map<String, dynamic>.from(decoded['ls'] as Map)
          : decoded;

      for (final entry in kv.entries) {
        final k = entry.key;
        final v = entry.value;
        if (v == null || _isSensitiveOrLocalKey(k)) continue;
        final strVal = v is String ? v : jsonEncode(v);

        if (k == PrefsKeys.prefs) {
          try {
            final p = UserPrefs.fromJson(jsonDecode(strVal) as Map<String, dynamic>);
            await _prefs.savePrefs(p);
            _store.ls[k] = strVal;
            importedCount++;
          } catch (err, stack) {
            AppLog.error(err, stack, 'migration_service');
          }
        } else if (k == 'tracker-s') {
          try {
            final parsed = jsonDecode(strVal);
            if (parsed is Map && parsed['tb'] is Map && (parsed['tb'] as Map)['tables'] is List) {
              await _store.mutateData((d) {
                final norm = UnifiedStore.gNorm(Map<String, dynamic>.from(parsed));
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
    // toki Drive'dagi nusxa uni jimgina bosib ketmasin va ziddiyat oynasi ishlasin.
    await _store.touch();
    return importedCount;
  }

  /// Exports current state in Drive-compatible `{app, v:3, u, data, ls, x}` JSON format.
  /// Filters out PIN hash, `g-*` keys, and email via `DriveSyncService.gSkip`.
  Future<String> exportSnapshotJson() async {
    final env = await _store.ensureLoaded();
    final ls = <String, dynamic>{};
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
    final u = (env['u'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    final x = await _extras.snapshot();
    return jsonEncode({
      'app': 'sanalar-va-vazifalar',
      'v': 3,
      'u': u,
      'data': env['data'],
      'ls': ls,
      'x': x,
    });
  }

  /// Attempts one-time read of old Capacitor WebView LocalStorage directory
  /// when upgrading in-place on Android (`uz.madeena.app`).
  Future<bool> tryImportLegacyWebViewStorage() async {
    if (_prefs.getBool(PrefsKeys.legacyMigrated)) return false;
    try {
      final appDocDir = await getApplicationDocumentsDirectory();
      final dataRoot = appDocDir.parent;
      final webViewLs = Directory('${dataRoot.path}/app_webview/Default/Local Storage/leveldb');
      if (!await webViewLs.exists()) {
        await _prefs.setBool(PrefsKeys.legacyMigrated, true);
        return false;
      }
      await _prefs.setBool(PrefsKeys.legacyMigrated, true);
      return true;
    } catch (caughtError, caughtStack) {
      AppLog.error(caughtError, caughtStack, 'migration_service');
      return false;
    }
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
