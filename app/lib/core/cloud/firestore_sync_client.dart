import '../models/keys.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'app_check.dart';

import '../../features/promo/promo_service.dart';
import 'sync_models.dart';

/// Bulut transport qatlami uchun interfeys (haqiqiy Firestore REST yoki unit test fake).
abstract class CloudSyncTransport {
  Future<void> applyOp(String uid, String idToken, SyncOutboxOp op);

  /// Bir nechta operatsiyani bitta atomar `commit` bilan yozadi.
  Future<void> applyOps(String uid, String idToken, List<SyncOutboxOp> ops);
  Future<List<SyncRecord>> fetchCollection(String uid, String idToken, String collection, {String? sinceIso});
  Future<int> deleteAllUserDocs(String uid, String idToken, List<String> collections);
}

/// Server yozishni rad etdi; [status] — HTTP kodi.
class CloudWriteException implements Exception {
  const CloudWriteException(this.status);
  final int status;

  /// Xato bitta yozuvga bog'liq bo'lishi mumkin (paketni bo'lib yuborish ma'noli).
  bool get isRecordError => status == 400 || status == 403;

  @override
  String toString() => 'Exception: Firestore yozish xatosi ($status)';
}

/// Firestore REST v1 orqali `users/{uid}/{collection}/{docId}` bilan ishlaydigan mijoz.
///
/// Server vaqti (`REQUEST_TIME`) ishlatiladi: qurilma soatiga ishonilmaydi.
/// 1 MiB limitidan oshadigan hujjatlar yuborilishidan oldin rad etiladi.
class FirestoreSyncClient implements CloudSyncTransport {
  /// Firestore hujjatining qat'iy limiti 1 MiB; xavfsiz chegara sifatida 900 KiB olamiz.
  static const int maxDocBytes = 900 * 1024;

  /// Bitta `commit` chegaralari (Firestore: 500 yozuv, 10 MiB) — zaxira bilan.
  static const int maxBatchOps = 200;
  static const int maxBatchBytes = 4 * 1024 * 1024;

  /// `runQuery` sahifasi va o'chirish paketi.
  static const int pageSize = 500;
  static const int deleteBatchSize = 400;
  static const Duration _timeout = Duration(seconds: 20);

  /// Barcha sinxronlanadigan foydalanuvchi subkolleksiyalari.
  static const List<String> userCollections = [
    'tasks',
    'tables',
    'dates',
    'timeline',
    'blocks',
    'memos',
    'counters',
    'prefs',
    'meta',
  ];

  final String projectId;
  final http.Client _http;

  FirestoreSyncClient({
    String? projectId,
    http.Client? client,
  })  : projectId = projectId ?? FirebasePromoConfig.projectId,
        _http = client ?? http.Client();

  String get _root => 'projects/$projectId/databases/(default)/documents';
  String get _base => 'https://firestore.googleapis.com/v1/$_root';

  /// [ops] ni `commit` paketlariga bo'ladi (soni va taxminiy hajmi bo'yicha).
  static bool isZikr(SyncOutboxOp op) =>
      op.collection == 'counters' || op.docId == 'data-zk' || op.docId.startsWith('pref-zk-');

  static List<List<SyncOutboxOp>> batches(List<SyncOutboxOp> ops) {
    final out = <List<SyncOutboxOp>>[];
    var current = <SyncOutboxOp>[];
    var bytes = 0;
    for (final op in ops) {
      // REST formati maydon nomlari va qochirish belgilari bilan kattaroq: 2 baravar + sarlavha.
      final size = utf8.encode(jsonEncode(op.payload)).length * 2 + 1024;
      if (current.isNotEmpty && (current.length >= maxBatchOps || bytes + size > maxBatchBytes)) {
        out.add(current);
        current = <SyncOutboxOp>[];
        bytes = 0;
      }
      current.add(op);
      bytes += size;
    }
    if (current.isNotEmpty) out.add(current);
    return out;
  }

  Map<String, Object?> _write(String uid, SyncOutboxOp op) {
    final delete = op.type == OutboxOpType.delete;
    final write = <String, Object?>{
      K.update: {
        K.name: '$_root/users/$uid/${op.collection}/${op.docId}',
        K.fields: <String, Object?>{
          K.id: _enc(op.docId),
          K.deviceId: _enc(op.deviceId),
          K.schemaVersion: _enc(op.schemaVersion),
          K.lastOpId: _enc(op.opId),
          if (!delete) K.deletedAt: const {K.nullValue: null},
          K.payload: _enc(delete ? <String, Object?>{} : op.payload),
          if (delete) 'expireAt': {
            'timestampValue': DateTime.now().toUtc().add(const Duration(days: 180)).toIso8601String(),
          },
        },
      },
      K.updateTransforms: [
        {K.fieldPath: 'updatedAt', K.setToServerValue: 'REQUEST_TIME'},
        if (delete) {K.fieldPath: 'deletedAt', K.setToServerValue: 'REQUEST_TIME'},
      ],
    };
    _assertSize(jsonEncode(write));
    return write;
  }

  @override
  Future<void> applyOp(String uid, String idToken, SyncOutboxOp op) => applyOps(uid, idToken, [op]);

  @override
  Future<void> applyOps(String uid, String idToken, List<SyncOutboxOp> all) async {
    // Zikr faqat telefonda qoladi: Firebase'ga yuborilmaydi.
    final ops = [for (final op in all) if (!isZikr(op)) op];
    if (ops.isEmpty) return;
    final body = jsonEncode({
      K.writes: [for (final op in ops) _write(uid, op)],
    });
    final res = await _post('$_base:commit', idToken, body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw CloudWriteException(res.statusCode);
    }
  }

  @override
  Future<List<SyncRecord>> fetchCollection(
    String uid,
    String idToken,
    String collection, {
    String? sinceIso,
  }) async {
    final parent = '$_base/users/$uid';
    final out = <SyncRecord>[];
    // Bitta paketdagi yozuvlarning `updatedAt` i bir xil bo'ladi, shuning uchun sahifalar
    // vaqt bo'yicha emas, (updatedAt, hujjat nomi) kursori bo'yicha davom etadi.
    List<Map<String, Object?>>? after;
    while (true) {
      final query = <String, Object?>{
        K.structuredQuery: {
          K.from: [
            {K.collectionId: collection}
          ],
          if (sinceIso != null && sinceIso.isNotEmpty)
            K.where: {
              K.fieldFilter: {
                K.field: {K.fieldPath: 'updatedAt'},
                K.op: 'GREATER_THAN',
                K.value: {K.timestampValue: sinceIso},
              }
            },
          K.orderBy: [
            {
              K.field: {K.fieldPath: 'updatedAt'},
              K.direction: 'ASCENDING',
            },
            {
              K.field: {K.fieldPath: '__name__'},
              K.direction: 'ASCENDING',
            },
          ],
          if (after != null) K.startAt: {K.values: after, K.before: false},
          K.limit: pageSize,
        }
      };
      final res = await _post('$parent:runQuery', idToken, jsonEncode(query));
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('Firestore o‘qish xatosi (${res.statusCode})');
      }
      final arr = jsonDecode(res.body);
      if (arr is! List) break;
      var count = 0;
      Map<String, Object?>? lastDoc;
      for (final row in arr) {
        if (row is! Map || row[K.document] is! Map) continue;
        final doc = row[K.document] as Map<String, Object?>;
        count++;
        lastDoc = doc;
        out.add(_record(collection, doc));
      }
      if (count < pageSize || lastDoc == null) break;
      final stamp = (lastDoc[K.fields] as Map?)?[K.updatedAt];
      if (stamp is! Map) break;
      after = [
        Map<String, Object?>.from(stamp),
        {K.referenceValue: lastDoc[K.name]},
      ];
    }
    return out;
  }

  static SyncRecord _record(String collection, Map<String, Object?> doc) {
    final fields = (doc[K.fields] as Map<String, Object?>?) ?? const {};
    final id = (doc[K.name]?.toString() ?? '').split('/').last;
    final updatedAt = _dec(fields[K.updatedAt]);
    final deletedAt = _dec(fields[K.deletedAt]);
    final payloadRaw = _dec(fields[K.payload]);
    final payload = payloadRaw is Map ? payloadRaw.cast<String, Object?>() : <String, Object?>{};
    return SyncRecord(
      id: id,
      collection: collection,
      payload: payload,
      serverUpdatedAtMs: updatedAt is DateTime ? updatedAt.millisecondsSinceEpoch : 0,
      deletedAtMs: deletedAt is DateTime ? deletedAt.millisecondsSinceEpoch : null,
      deviceId: _dec(fields[K.deviceId])?.toString() ?? '',
      schemaVersion: (_dec(fields[K.schemaVersion]) as num?)?.toInt() ?? SyncRecord.currentSchemaVersion,
      lastOpId: _dec(fields[K.lastOpId])?.toString() ?? '',
    );
  }

  /// Akkauntni o'chirganda `users/{uid}/...` ostidagi barcha hujjatlarni partiyalab o'chiradi.
  @override
  Future<int> deleteAllUserDocs(String uid, String idToken, List<String> collections) async {
    var deleted = 0;
    for (final col in collections) {
      final docs = await fetchCollection(uid, idToken, col);
      for (var i = 0; i < docs.length; i += deleteBatchSize) {
        final part = docs.skip(i).take(deleteBatchSize).toList();
        final writes = [
          for (final d in part) {K.delete: '$_root/users/$uid/$col/${d.id}'}
        ];
        final res = await _post('$_base:commit', idToken, jsonEncode({K.writes: writes}));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('Bulut ma’lumotlari o‘chirilmadi ($col: ${res.statusCode})');
        }
        deleted += part.length;
      }
    }
    // Oxirida `users/{uid}` ildiz hujjatini ham o'chiramiz. Xato chaqiruvchiga
    // qaytadi: akkaunt uzilmaydi va o'chirishni qayta urinish mumkin.
    final root = await _http
        .delete(
          Uri.parse('$_base/users/$uid'),
          headers: await appCheckHeaders(Uri.parse('$_base/users/$uid'), {K.Authorization: 'Bearer $idToken'}),
        )
        .timeout(_timeout);
    if ((root.statusCode < 200 || root.statusCode >= 300) && root.statusCode != 404) {
      throw Exception('Bulut ma’lumotlari o‘chirilmadi (users: ${root.statusCode})');
    }
    return deleted;
  }

  void _assertSize(String jsonBody) {
    final bytes = utf8.encode(jsonBody).length;
    if (bytes > maxDocBytes) {
      throw const FormatException('Yozuv hajmi 1 MiB chegarasidan oshdi.');
    }
  }

  Future<http.Response> _post(String url, String idToken, String body) async {
    final uri = Uri.parse(url);
    final headers = await appCheckHeaders(uri, {
      K.Authorization: 'Bearer $idToken',
      K.ContentType: 'application/json',
    });
    const maxAttempts = 3;
    for (var attempt = 1; ; attempt++) {
      try {
        final res = await _http.post(uri, headers: headers, body: body).timeout(_timeout);
        final retryable = res.statusCode == 429 || res.statusCode == 502 || res.statusCode == 503 || res.statusCode == 504;
        if (!retryable || attempt >= maxAttempts) return res;
      } on TimeoutException {
        if (attempt >= maxAttempts) rethrow;
      } on SocketException {
        if (attempt >= maxAttempts) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 400 * (1 << (attempt - 1))));
    }
  }

  static Map<String, Object?> _enc(Object? v) {
    if (v == null) return const {K.nullValue: null};
    if (v is bool) return {K.booleanValue: v};
    if (v is int) return {K.integerValue: '$v'};
    if (v is double) return {K.doubleValue: v};
    if (v is String) return {K.stringValue: v};
    if (v is DateTime) return {K.timestampValue: v.toUtc().toIso8601String()};
    if (v is List) return {K.arrayValue: {K.values: v.map(_enc).toList()}};
    if (v is Map) {
      return {
        K.mapValue: {
          K.fields: v.map((k, val) => MapEntry(k.toString(), _enc(val))),
        }
      };
    }
    return {K.stringValue: v.toString()};
  }

  static Object? _dec(Object? v) {
    if (v is! Map) return null;
    if (v.containsKey('nullValue')) return null;
    if (v.containsKey('stringValue')) return v[K.stringValue];
    if (v.containsKey('integerValue')) return int.tryParse(v[K.integerValue].toString()) ?? 0;
    if (v.containsKey('doubleValue')) return double.tryParse(v[K.doubleValue].toString()) ?? 0.0;
    if (v.containsKey('booleanValue')) return v[K.booleanValue] == true;
    if (v.containsKey('timestampValue')) return DateTime.tryParse(v[K.timestampValue].toString());
    if (v.containsKey('arrayValue')) {
      final vals = (v[K.arrayValue]?[K.values] as List?) ?? const [];
      return vals.map(_dec).toList();
    }
    if (v.containsKey('mapValue')) {
      final fields = (v[K.mapValue]?[K.fields] as Map?) ?? const {};
      return fields.map((k, val) => MapEntry(k.toString(), _dec(val)));
    }
    return null;
  }
}
