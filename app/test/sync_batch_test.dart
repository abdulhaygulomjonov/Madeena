import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:madeena_app/core/cloud/firestore_sync_client.dart';
import 'package:madeena_app/core/cloud/sync_models.dart';

SyncOutboxOp _op(int i, {OutboxOpType type = OutboxOpType.upsert}) => SyncOutboxOp(
      opId: 'op$i',
      collection: 'tasks',
      docId: 'd$i',
      type: type,
      payload: {'j': '$i'},
      deviceId: 'dev',
      createdSeq: i,
    );

Map<String, dynamic> _row(int i) => {
      'document': {
        'name': 'projects/p/databases/(default)/documents/users/u/tasks/d$i',
        'fields': {
          // Bitta paket: hamma yozuvda bir xil vaqt.
          'updatedAt': {'timestampValue': '2027-01-01T00:00:00.123Z'},
          'payload': {'mapValue': {'fields': <String, dynamic>{}}},
        },
      },
    };

void main() {
  test('paketlar 200 tadan oshmaydi va tartib saqlanadi', () {
    final b = FirestoreSyncClient.batches([for (var i = 0; i < 450; i++) _op(i)]);
    expect([for (final x in b) x.length], [200, 200, 50]);
    expect(b.last.last.opId, 'op449');
    expect(FirestoreSyncClient.batches(const []), isEmpty);
  });

  test('applyOps bitta commit yuboradi', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = FirestoreSyncClient(
      projectId: 'p',
      client: MockClient((req) async {
        bodies.add(jsonDecode(req.body) as Map<String, dynamic>);
        return http.Response('{}', 200);
      }),
    );
    await client.applyOps('u', 't', [_op(1), _op(2, type: OutboxOpType.delete)]);
    expect(bodies, hasLength(1));
    final writes = bodies.single['writes'] as List;
    expect(writes, hasLength(2));
    expect(writes[0]['updateTransforms'], hasLength(1));
    expect(writes[1]['updateTransforms'], hasLength(2));
  });

  test('rad etilgan paket status kodi bilan xato beradi', () async {
    final client = FirestoreSyncClient(
      projectId: 'p',
      client: MockClient((_) async => http.Response('{}', 403)),
    );
    await expectLater(
      client.applyOps('u', 't', [_op(1)]),
      throwsA(isA<CloudWriteException>().having((e) => e.isRecordError, 'isRecordError', true)),
    );
  });

  test('bir xil vaqtli 500 tadan ortiq yozuv hujjat kursori bilan to‘liq o‘qiladi', () async {
    final queries = <Map<String, dynamic>>[];
    final client = FirestoreSyncClient(
      projectId: 'p',
      client: MockClient((req) async {
        queries.add((jsonDecode(req.body) as Map)['structuredQuery'] as Map<String, dynamic>);
        final first = queries.length == 1;
        return http.Response(
          jsonEncode([for (var i = first ? 0 : 500; i < (first ? 500 : 620); i++) _row(i)]),
          200,
        );
      }),
    );
    final out = await client.fetchCollection('u', 't', 'tasks');
    expect(out, hasLength(620));
    expect(queries, hasLength(2));
    expect(queries[0].containsKey('startAt'), isFalse);
    expect(queries[1]['startAt']['before'], isFalse);
    expect(queries[1]['startAt']['values'][1]['referenceValue'], endsWith('/tasks/d499'));
  });
}
