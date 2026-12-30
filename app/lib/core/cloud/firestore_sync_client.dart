import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../features/promo/promo_service.dart';
import '../app_log.dart';
import 'sync_models.dart';

/// Bulut transport qatlami uchun interfeys (haqiqiy Firestore REST yoki unit test fake).
abstract class CloudSyncTransport {
  Future<void> applyOp(String uid, String idToken, SyncOutboxOp op);
  Future<List<SyncRecord>> fetchCollection(String uid, String idToken, String collection, {String? sinceIso});
  Future<int> deleteAllUserDocs(String uid, String idToken, List<String> collections);
}

/// Firestore REST v1 orqali `users/{uid}/{collection}/{docId}` bilan ishlaydigan mijoz.
///
/// Server vaqti (`REQUEST_TIME`) ishlatiladi: qurilma soatiga ishonilmaydi.
/// 1 MiB limitidan oshadigan hujjatlar yuborilishidan oldin rad etiladi.
class FirestoreSyncClient implements CloudSyncTransport {
  /// Firestore hujjatining qat'iy limiti 1 MiB; xavfsiz chegara sifatida 900 KiB olamiz.
  static const int maxDocBytes = 900 * 1024;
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

  @override
  Future<void> applyOp(String uid, String idToken, SyncOutboxOp op) async {
    final docPath = '$_root/users/$uid/${op.collection}/${op.docId}';
    final Map<String, dynamic> fields;
    final List<Map<String, dynamic>> transforms = [
      {'fieldPath': 'updatedAt', 'setToServerValue': 'REQUEST_TIME'},
    ];

    if (op.type == OutboxOpType.delete) {
      fields = <String, dynamic>{
        'id': _enc(op.docId),
        'deviceId': _enc(op.deviceId),
        'schemaVersion': _enc(op.schemaVersion),
        'lastOpId': _enc(op.opId),
        'payload': _enc(<String, dynamic>{}),
      };
      transforms.add({'fieldPath': 'deletedAt', 'setToServerValue': 'REQUEST_TIME'});
    } else if (op.type == OutboxOpType.counterDelta) {
      final delta = (op.payload['delta'] as num?)?.toInt() ?? 0;
      fields = <String, dynamic>{
        'id': _enc(op.docId),
        'deviceId': _enc(op.deviceId),
        'schemaVersion': _enc(op.schemaVersion),
        'lastOpId': _enc(op.opId),
      };
      // Idempotentlik: `ops.<opId> = delta` + server `increment(delta)`.
      transforms.add({
        'fieldPath': 'value',
        'increment': {'integerValue': '$delta'},
      });
      final opKey = op.opId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final opField = 'ops.`$opKey`';
      // Maskadagi maydon qiymatsiz qolsa Firestore uni o'chiradi.
      fields['ops'] = _enc(<String, dynamic>{opKey: delta});
      fields['payload'] = _enc(<String, dynamic>{
        'lastDelta': delta,
        'lastOpId': op.opId,
      });
      final writeBody = <String, dynamic>{
        'writes': [
          {
            'update': {'name': docPath, 'fields': fields},
            'updateMask': {
              'fieldPaths': ['id', 'deviceId', 'schemaVersion', 'lastOpId', 'payload', opField],
            },
            'updateTransforms': transforms,
          },
        ],
      };
      final encoded = jsonEncode(writeBody);
      _assertSize(encoded);
      final res = await _post('$_base:commit', idToken, encoded);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('Firestore counter xatosi (${res.statusCode})');
      }
      return;
    } else {
      fields = <String, dynamic>{
        'id': _enc(op.docId),
        'deviceId': _enc(op.deviceId),
        'schemaVersion': _enc(op.schemaVersion),
        'lastOpId': _enc(op.opId),
        'deletedAt': const {'nullValue': null},
        'payload': _enc(op.payload),
      };
    }

    final writeBody = <String, dynamic>{
      'writes': [
        {
          'update': {'name': docPath, 'fields': fields},
          'updateTransforms': transforms,
        },
      ],
    };
    final encoded = jsonEncode(writeBody);
    _assertSize(encoded);
    final res = await _post('$_base:commit', idToken, encoded);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Firestore yozish xatosi (${res.statusCode})');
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
    final query = <String, dynamic>{
      'structuredQuery': {
        'from': [
          {'collectionId': collection}
        ],
        if (sinceIso != null && sinceIso.isNotEmpty)
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'updatedAt'},
              'op': 'GREATER_THAN',
              'value': {'timestampValue': sinceIso},
            }
          },
        'orderBy': [
          {
            'field': {'fieldPath': 'updatedAt'},
            'direction': 'ASCENDING',
          }
        ],
        'limit': 500,
      }
    };
    final res = await _post('$parent:runQuery', idToken, jsonEncode(query));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Firestore o‘qish xatosi (${res.statusCode})');
    }
    final arr = jsonDecode(res.body);
    if (arr is! List) return const [];
    final out = <SyncRecord>[];
    for (final row in arr) {
      if (row is! Map || row['document'] is! Map) continue;
      final doc = row['document'] as Map<String, dynamic>;
      final fields = (doc['fields'] as Map<String, dynamic>?) ?? const {};
      final id = (doc['name']?.toString() ?? '').split('/').last;
      final updatedAt = _dec(fields['updatedAt']);
      final deletedAt = _dec(fields['deletedAt']);
      final payloadRaw = _dec(fields['payload']);
      final payload = payloadRaw is Map ? payloadRaw.cast<String, dynamic>() : <String, dynamic>{};
      out.add(SyncRecord(
        id: id,
        collection: collection,
        payload: payload,
        serverUpdatedAtMs: updatedAt is DateTime ? updatedAt.millisecondsSinceEpoch : 0,
        deletedAtMs: deletedAt is DateTime ? deletedAt.millisecondsSinceEpoch : null,
        deviceId: _dec(fields['deviceId'])?.toString() ?? '',
        schemaVersion: (_dec(fields['schemaVersion']) as num?)?.toInt() ?? SyncRecord.currentSchemaVersion,
        lastOpId: _dec(fields['lastOpId'])?.toString() ?? '',
      ));
    }
    return out;
  }

  /// Akkauntni o'chirganda `users/{uid}/...` ostidagi barcha hujjatlarni partiyalab o'chiradi.
  @override
  Future<int> deleteAllUserDocs(String uid, String idToken, List<String> collections) async {
    var deleted = 0;
    for (final col in collections) {
      while (true) {
        final docs = await fetchCollection(uid, idToken, col);
        if (docs.isEmpty) break;
        final writes = [
          for (final d in docs) {'delete': '$_root/users/$uid/$col/${d.id}'}
        ];
        final res = await _post('$_base:commit', idToken, jsonEncode({'writes': writes}));
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('Bulut ma’lumotlari o‘chirilmadi ($col: ${res.statusCode})');
        }
        deleted += docs.length;
        if (docs.length < 500) break;
      }
    }
    // Oxirida `users/{uid}` ildiz hujjatini ham o'chiramiz.
    try {
      await _http
          .delete(
            Uri.parse('$_base/users/$uid'),
            headers: {'Authorization': 'Bearer $idToken'},
          )
          .timeout(_timeout);
    } catch (err, st) {
      AppLog.error(err, st, 'firestore_sync');
    }
    return deleted;
  }

  void _assertSize(String jsonBody) {
    final bytes = utf8.encode(jsonBody).length;
    if (bytes > maxDocBytes) {
      throw const FormatException('Yozuv hajmi 1 MiB chegarasidan oshdi.');
    }
  }

  Future<http.Response> _post(String url, String idToken, String body) => _http
      .post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: body,
      )
      .timeout(_timeout);

  static Map<String, dynamic> _enc(dynamic v) {
    if (v == null) return const {'nullValue': null};
    if (v is bool) return {'booleanValue': v};
    if (v is int) return {'integerValue': '$v'};
    if (v is double) return {'doubleValue': v};
    if (v is String) return {'stringValue': v};
    if (v is DateTime) return {'timestampValue': v.toUtc().toIso8601String()};
    if (v is List) return {'arrayValue': {'values': v.map(_enc).toList()}};
    if (v is Map) {
      return {
        'mapValue': {
          'fields': v.map((k, val) => MapEntry(k.toString(), _enc(val))),
        }
      };
    }
    return {'stringValue': v.toString()};
  }

  static dynamic _dec(dynamic v) {
    if (v is! Map) return null;
    if (v.containsKey('nullValue')) return null;
    if (v.containsKey('stringValue')) return v['stringValue'];
    if (v.containsKey('integerValue')) return int.tryParse(v['integerValue'].toString()) ?? 0;
    if (v.containsKey('doubleValue')) return double.tryParse(v['doubleValue'].toString()) ?? 0.0;
    if (v.containsKey('booleanValue')) return v['booleanValue'] == true;
    if (v.containsKey('timestampValue')) return DateTime.tryParse(v['timestampValue'].toString());
    if (v.containsKey('arrayValue')) {
      final vals = (v['arrayValue']?['values'] as List?) ?? const [];
      return vals.map(_dec).toList();
    }
    if (v.containsKey('mapValue')) {
      final fields = (v['mapValue']?['fields'] as Map?) ?? const {};
      return fields.map((k, val) => MapEntry(k.toString(), _dec(val)));
    }
    return null;
  }
}
