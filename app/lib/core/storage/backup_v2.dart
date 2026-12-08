import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../native_bridge/native_channel.dart';
import 'migration_service.dart';
import 'prefs_store.dart';

/// Zaxira tizimi v2 (`block-06.js` analogi):
/// - Har yozuvda native `saveState` + `saveDocBackup`
/// - 6 soatlik va 60 kunlik snapshotlar
/// - O'chirish belgilari (`__tomb`) bilan birlashtirish (`mergeSnapshots`)
class BackupV2Service {
  static const String _tombKey = 'backup-v2-tomb';
  static const String _last6hKey = 'backup-v2-last-6h';

  final MigrationService _migration;
  final NativeChannel _native;
  final PrefsStore _prefs;

  BackupV2Service(this._migration, this._native, this._prefs);

  Future<void> saveIncrementalSnapshot() async {
    final json = await _migration.exportSnapshotJson();
    await _native.saveState(json);
    final now = DateTime.now().millisecondsSinceEpoch;
    final last6h = int.tryParse(_prefs.getString(_last6hKey) ?? '0') ?? 0;
    if (now - last6h >= 6 * 3600 * 1000) {
      await _native.saveDocBackup(json);
      await _prefs.setString(_last6hKey, '$now');
    }
  }

  Future<void> markTombstone(String key) async {
    final raw = _prefs.getString(_tombKey) ?? '{}';
    final map = (jsonDecode(raw) as Map<String, dynamic>);
    map[key] = DateTime.now().millisecondsSinceEpoch;
    await _prefs.setString(_tombKey, jsonEncode(map));
  }

  Future<int> restoreFromNativeBackup() async {
    final raw = await _native.loadState();
    if (raw.isEmpty) return 0;
    return _migration.importSnapshotJson(raw);
  }
}

final backupV2Provider = Provider<BackupV2Service>((ref) {
  return BackupV2Service(
    ref.watch(migrationServiceProvider),
    ref.watch(nativeChannelProvider),
    ref.watch(prefsStoreProvider),
  );
});
