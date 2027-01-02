import 'package:flutter/foundation.dart' show compute;
import '../models/keys.dart';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../app_log.dart';
import '../storage/prefs_store.dart';
import 'sync_data_probe.dart';
import 'sync_models.dart';
import 'sync_outbox.dart';

/// Eski lokal (`current.json` + `SharedPreferences`) va Drive (`tracker-sync.json`)
/// ma'lumotlarini yangi yozuv-darajasidagi outbox formatiga xavfsiz, qaytariladigan
/// va takror ishlatsa bo'ladigan (idempotent) migratsiya qiladi.
class LegacyMigrator {
  static const String migratedKey = 'sync-migrated-v1';
  static const int _maxPreMigrationBackups = 3;

  final PrefsStore _prefs;
  final SyncOutbox _outbox;
  final Future<void> Function(Map<String, Object?> pack)? _backupWriter;

  LegacyMigrator(
    this._prefs,
    this._outbox, {
    Future<void> Function(Map<String, Object?> pack)? backupWriter,
  }) : _backupWriter = backupWriter;

  bool get isMigrated => _prefs.getString(migratedKey) == '1';

  /// Qayta chaqirilsa ikki marta yozmaydi (idempotent).
  /// Migratsiya boshlanishidan oldin lokal zaxira nusxa olinadi.
  Future<int> migrateEnvelope(Map<String, Object?> pack, {bool force = false}) async {
    if (isMigrated && !force) return 0;
    if (!SyncDataProbe.hasUserData(pack)) {
      await _prefs.setString(migratedKey, '1');
      return 0;
    }

    // Qaytarilishi uchun migratsiyadan oldingi lokal zaxira.
    if (_backupWriter != null) {
      await _backupWriter(pack);
    } else {
      await savePreReplaceBackup(pack, prefix: 'premigrate');
    }

    var enqueued = 0;
    final data = (pack[K.data] as Map?)?.cast<String, Object?>() ?? const {};
    final ls = (pack[K.ls] as Map?)?.cast<String, Object?>() ?? const {};
    final x = (pack[K.x] as Map?)?.cast<String, Object?>() ?? const {};
    final xPrefs = (x[K.prefs] as Map?)?.cast<String, Object?>() ?? const {};

    Object? pref(String k) => xPrefs.containsKey(k) ? xPrefs[k] : ls[k];

    // 1. Tasks
    final tasks = (data[K.tasks] as List?) ?? const [];
    for (var i = 0; i < tasks.length; i++) {
      final item = tasks[i];
      if (item is! Map) continue;
      final id = _safeDocId(item[K.id] ?? 'task_$i');
      await _outbox.enqueue(
        collection: 'tasks',
        docId: id,
        type: OutboxOpType.upsert,
        payload: item.cast<String, Object?>(),
        opId: 'mig-task-$id',
      );
      enqueued++;
    }

    // 2. Dates
    final dates = (data[K.dates] as List?) ?? const [];
    for (var i = 0; i < dates.length; i++) {
      final item = dates[i];
      if (item is! Map) continue;
      final id = _safeDocId(item[K.id] ?? 'date_$i');
      await _outbox.enqueue(
        collection: 'dates',
        docId: id,
        type: OutboxOpType.upsert,
        payload: item.cast<String, Object?>(),
        opId: 'mig-date-$id',
      );
      enqueued++;
    }

    // 3. Tables (har jadval alohida hujjat).
    final tb = (data[K.tb] as Map?)?.cast<String, Object?>() ?? const {};
    final tables = (tb[K.tables] as List?) ?? const [];
    for (var i = 0; i < tables.length; i++) {
      final item = tables[i];
      if (item is! Map) continue;
      final id = _safeDocId(item[K.id] ?? 'table_$i');
      await _outbox.enqueue(
        collection: 'tables',
        docId: id,
        type: OutboxOpType.upsert,
        payload: item.cast<String, Object?>(),
        opId: 'mig-table-$id',
      );
      enqueued++;
    }

    // 4. Blocks va acts
    for (final col in ['blocks', 'acts']) {
      final list = (data[col] as List?) ?? const [];
      for (var i = 0; i < list.length; i++) {
        final item = list[i];
        if (item is! Map) continue;
        final id = _safeDocId('${col}_${item[K.id] ?? i}');
        await _outbox.enqueue(
          collection: 'blocks',
          docId: id,
          type: OutboxOpType.upsert,
          payload: {K.uSrc: col, ...item.cast<String, Object?>()},
          opId: 'mig-$id',
        );
        enqueued++;
      }
    }

    // 5. `home-timeline` (faqat standart 5 namoz bo'lmagan bo'lsa)
    if (SyncDataProbe.countCustomTimelineItems(pref('home-timeline')) > 0) {
      await _outbox.enqueue(
        collection: 'timeline',
        docId: 'home_timeline',
        type: OutboxOpType.upsert,
        payload: {K.raw: pref('home-timeline').toString()},
        opId: 'mig-timeline-home',
      );
      enqueued++;
    }

    // 6. `nd-memos`
    final rawMemos = pref('nd-memos');
    if (rawMemos != null && rawMemos.toString().trim().isNotEmpty && rawMemos.toString().trim() != '[]') {
      await _outbox.enqueue(
        collection: 'memos',
        docId: 'nd_memos',
        type: OutboxOpType.upsert,
        payload: {K.raw: rawMemos.toString()},
        opId: 'mig-memos-nd',
      );
      enqueued++;
    }

    // 7. Sanagichlar (`zk-total`, `nd-shop.bonus`, `nd-v1.stars`)
    final zkTot = int.tryParse(pref('zk-total')?.toString() ?? '') ?? 0;
    if (zkTot > 0) {
      await _outbox.enqueue(
        collection: 'counters',
        docId: 'zikr_total',
        type: OutboxOpType.upsert,
        payload: {K.base: zkTot, K.ops: <String, int>{}, K.total: zkTot},
        opId: 'mig-counter-zikr',
      );
      enqueued++;
    }

    // 8. `nd-v1` (fokus), `nd-shop`, `tracker-prefs`, profil
    for (final key in ['nd-v1', 'nd-shop', 'tracker-prefs', 'profile-name', 'profile-surname', 'zk-list']) {
      final v = pref(key);
      if (v == null || v.toString().isEmpty) continue;
      final docId = _safeDocId(key);
      await _outbox.enqueue(
        collection: 'prefs',
        docId: docId,
        type: OutboxOpType.upsert,
        payload: {K.key: key, K.value: v.toString()},
        opId: 'mig-pref-$docId',
      );
      enqueued++;
    }

    await _prefs.setString(migratedKey, '1');
    return enqueued;
  }

  /// Almashtirish yoki migratsiyadan oldin lokal zaxira nusxa oladi (oxirgi 3 tasi saqlanadi).
  static Future<File?> savePreReplaceBackup(
    Map<String, Object?> pack, {
    String prefix = 'prelocal',
  }) async {
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/orig/drive_backups');
      await dir.create(recursive: true);
      final file = File('${dir.path}/${prefix}_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(await compute(jsonEncode, pack), flush: true);
      final all = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.contains('${prefix}_'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      for (final old in all.skip(_maxPreMigrationBackups)) {
        try {
          await old.delete();
        } catch (err, st) {
          AppLog.error(err, st, 'legacy_migrator');
        }
      }
      return file;
    } catch (err, st) {
      AppLog.error(err, st, 'legacy_migrator');
      return null;
    }
  }

  static String _safeDocId(Object raw) {
    final cleaned = raw.toString().trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    if (cleaned.isEmpty) return 'doc_${DateTime.now().millisecondsSinceEpoch}';
    return cleaned.length > 96 ? cleaned.substring(0, 96) : cleaned;
  }
}
