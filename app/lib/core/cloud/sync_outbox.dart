import '../models/keys.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../app_log.dart';
import 'sync_models.dart';

/// Outbox va sinxron holatini saqlash uchun abstrakt interfeys (unit testlar uchun in-memory ham bo'ladi).
abstract class OutboxStorage {
  Future<String?> read();
  Future<void> write(String json);
}

class FileOutboxStorage implements OutboxStorage {
  FileOutboxStorage([this.name = 'sync_outbox.json']) : rethrowReadErrors = false;
  FileOutboxStorage.strict(String name) : name = name, rethrowReadErrors = true;

  final String name;
  final bool rethrowReadErrors;

  Future<File> _file() async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/orig/sync');
    await dir.create(recursive: true);
    return File('${dir.path}/$name');
  }

  @override
  Future<String?> read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      return await f.readAsString();
    } catch (err, st) {
      AppLog.error(err, st, 'sync_outbox');
      if (rethrowReadErrors) rethrow;
      return null;
    }
  }

  @override
  Future<void> write(String json) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(json, flush: true);
    await tmp.rename(f.path);
  }

  /// Buzilgan sync holati faylini diagnostika uchun saqlab, faol faylni ajratadi.
  Future<void> quarantine() async {
    final f = await _file();
    if (!await f.exists()) return;
    final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final target = File('${f.path}.corrupt.$stamp');
    await f.rename(target.path);
  }
}

class MemoryOutboxStorage implements OutboxStorage {
  String? _data;
  @override
  Future<String?> read() async => _data;
  @override
  Future<void> write(String json) async => _data = json;
}

/// Offline-first Outbox navbati:
/// - Har o'zgarish avval lokal bazaga yoziladi, keyin shu navbatga qo'shiladi.
/// - `opId` bo'yicha idempotent (bir operatsiya ikki marta yuborilmaydi / qo'shilmaydi).
/// - Eksponensial backoff: 5s → 15s → 30s → 60s → 120s → 300s.
/// - Yarmida uzilgan sinxron qayta ochilganda xavfsiz davom etadi.
class SyncOutbox {
  static const List<int> backoffSeconds = [5, 15, 30, 60, 120, 300];
  static const int _maxAppliedOps = 200;

  final OutboxStorage _storage;
  bool _loaded = false;
  int _seq = 0;
  String _deviceId = '';
  final List<SyncOutboxOp> _ops = [];
  final Set<String> _appliedOpIds = {};
  final List<String> _appliedOrder = [];

  SyncOutbox({OutboxStorage? storage}) : _storage = storage ?? FileOutboxStorage();

  String get deviceId => _deviceId;
  int get length => _ops.length;
  bool get isEmpty => _ops.isEmpty;
  List<SyncOutboxOp> get ops => List.unmodifiable(_ops);

  bool _held = false;

  /// [body] davomida navbat har operatsiyada emas, oxirida bir marta diskka yoziladi
  /// (minglab qatorda juda sekinlashmasin). Uzilib qolsa `RecordSync` qayta hisoblaydi.
  Future<void> batch(Future<void> Function() body) async {
    await ensureLoaded();
    _held = true;
    try {
      await body();
    } finally {
      _held = false;
      await _persist();
    }
  }

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final raw = await _storage.read();
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final m = jsonDecode(raw) as Map<String, Object?>;
        _deviceId = (m[K.deviceId]?.toString() ?? '').trim();
        _seq = (m[K.seq] as num?)?.toInt() ?? 0;
        final list = (m[K.ops] as List?) ?? const [];
        for (final item in list) {
          if (item is Map) {
            final op = SyncOutboxOp.fromJson(item.cast<String, Object?>());
            if (op.opId.isNotEmpty) _ops.add(op);
          }
        }
        final applied = (m[K.applied] as List?) ?? const [];
        for (final id in applied) {
          final s = id.toString();
          if (s.isNotEmpty && _appliedOpIds.add(s)) _appliedOrder.add(s);
        }
      } catch (err, st) {
        AppLog.error(err, st, 'sync_outbox');
        if (_storage is FileOutboxStorage) {
          try { await _storage.quarantine(); } catch (e, s) { AppLog.error(e, s, 'sync_outbox'); }
        }
        _ops.clear();
        _appliedOpIds.clear();
        _appliedOrder.clear();
        _seq = 0;
        _deviceId = '';
      }
    }
    if (_deviceId.isEmpty) {
      _deviceId = _generateDeviceId();
      await _persist();
    }
  }

  /// Navbatga yangi operatsiya qo'shadi (takror `opId` bo'lsa e'tiborsiz qoldiradi).
  /// Bir xil `(collection, docId)` uchun navbat oxirgi holatga siqiladi.
  Future<SyncOutboxOp> enqueue({
    required String collection,
    required String docId,
    required OutboxOpType type,
    required Map<String, Object?> payload,
    String? opId,
  }) async {
    await ensureLoaded();
    final id = opId ?? _nextOpId();

    // Takror `opId` — idempotentlik.
    if (_appliedOpIds.contains(id) || _ops.any((o) => o.opId == id)) {
      return _ops.firstWhere(
        (o) => o.opId == id,
        orElse: () => SyncOutboxOp(
          opId: id,
          collection: collection,
          docId: docId,
          type: type,
          payload: payload,
          deviceId: _deviceId,
          createdSeq: _seq,
        ),
      );
    }

    _seq++;
    _ops.removeWhere(
      (o) => o.collection == collection && o.docId == docId,
    );

    final op = SyncOutboxOp(
      opId: id,
      collection: collection,
      docId: docId,
      type: type,
      payload: Map<String, Object?>.from(payload),
      deviceId: _deviceId,
      createdSeq: _seq,
    );
    _ops.add(op);
    await _persist();
    return op;
  }

  /// Hozir yuborishga tayyor operatsiyalarni qaytaradi (backoff muddati o'tganlar).
  List<SyncOutboxOp> readyOps({int? nowMs}) {
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return [for (final op in _ops) if (op.nextRetryAtMs <= now) op];
  }

  /// Server muvaffaqiyatli qabul qildi: navbatdan olib tashlab, `applied` ga yozamiz.
  Future<void> markDone(String opId) async {
    await ensureLoaded();
    _ops.removeWhere((o) => o.opId == opId);
    _recordApplied(opId);
    await _persist();
  }

  /// [markDone] ning paket varianti: diskka bir marta yoziladi.
  Future<void> markDoneAll(Iterable<String> opIds) async {
    await ensureLoaded();
    final ids = opIds.toSet();
    _ops.removeWhere((o) => ids.contains(o.opId));
    ids.forEach(_recordApplied);
    await _persist();
  }

  /// Xato yuz berdi: eksponensial backoff bilan qayta urinish vaqtini belgilaymiz.
  Future<void> markFailed(String opId, {int? nowMs}) => markFailedAll([opId], nowMs: nowMs);

  Future<void> markFailedAll(Iterable<String> opIds, {int? nowMs}) async {
    await ensureLoaded();
    final ids = opIds.toSet();
    final now = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    for (var i = 0; i < _ops.length; i++) {
      final op = _ops[i];
      if (!ids.contains(op.opId)) continue;
      final nextAttempts = op.attempts + 1;
      final waitIdx = (nextAttempts - 1).clamp(0, backoffSeconds.length - 1);
      _ops[i] = op.copyWith(
        attempts: nextAttempts,
        nextRetryAtMs: now + backoffSeconds[waitIdx] * 1000,
      );
    }
    await _persist();
  }

  /// Internet qaytganida barcha backoff kutishlarini bekor qilib darhol yuborishga tayyorlaydi.
  Future<void> resetBackoffs() async {
    await ensureLoaded();
    for (var i = 0; i < _ops.length; i++) {
      if (_ops[i].nextRetryAtMs != 0) {
        _ops[i] = _ops[i].copyWith(nextRetryAtMs: 0);
      }
    }
    await _persist();
  }

  Future<void> clearAll() async {
    await ensureLoaded();
    _ops.clear();
    await _persist();
  }

  bool isApplied(String opId) => _appliedOpIds.contains(opId);

  void _recordApplied(String opId) {
    if (!_appliedOpIds.add(opId)) return;
    _appliedOrder.add(opId);
    while (_appliedOrder.length > _maxAppliedOps) {
      final oldest = _appliedOrder.removeAt(0);
      _appliedOpIds.remove(oldest);
    }
  }

  String _nextOpId() {
    final rnd = Random.secure().nextInt(0x7fffffff).toRadixString(36);
    final shortDev = _deviceId.length >= 6 ? _deviceId.substring(0, 6) : _deviceId;
    return '$shortDev-${_seq + 1}-$rnd';
  }

  static String _generateDeviceId() {
    final r = Random.secure();
    final bytes = List<int>.generate(8, (_) => r.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _persist() async {
    if (_held) return;
    final data = <String, Object?>{
      K.deviceId: _deviceId,
      K.seq: _seq,
      K.ops: [for (final o in _ops) o.toJson()],
      K.applied: _appliedOrder,
    };
    await _storage.write(jsonEncode(data));
  }
}
