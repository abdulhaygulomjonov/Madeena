import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/cloud_sync_service.dart';
import 'package:madeena_app/core/cloud/firestore_sync_client.dart';
import 'package:madeena_app/core/cloud/legacy_migrator.dart';
import 'package:madeena_app/core/cloud/sync_data_probe.dart';
import 'package:madeena_app/core/cloud/sync_models.dart';
import 'package:madeena_app/core/cloud/sync_outbox.dart';

import 'helpers/test_env.dart';

class _FakeTransport implements CloudSyncTransport {
  bool failNext = false;
  bool timeout = false;
  int calls = 0;
  final List<SyncOutboxOp> appliedOps = [];
  final Map<String, Map<String, SyncRecord>> store = {};

  @override
  Future<void> applyOp(String uid, String idToken, SyncOutboxOp op) async {
    calls++;
    if (timeout) throw TimeoutException('sekin');
    if (failNext) {
      failNext = false;
      throw Exception('Tarmoq uzildi');
    }
    appliedOps.add(op);
    final key = '$uid/${op.collection}';
    store.putIfAbsent(key, () => {});
    store[key]![op.docId] = SyncRecord(
      id: op.docId,
      collection: op.collection,
      payload: op.payload,
      serverUpdatedAtMs: DateTime.now().millisecondsSinceEpoch,
      deletedAtMs: op.type == OutboxOpType.delete ? DateTime.now().millisecondsSinceEpoch : null,
      deviceId: op.deviceId,
      lastOpId: op.opId,
    );
  }

  @override
  Future<void> applyOps(String uid, String idToken, List<SyncOutboxOp> ops) async {
    // Atomar paket: xato bo'lsa birinchi yozuvdayoq tashlanadi.
    for (final op in ops) {
      await applyOp(uid, idToken, op);
    }
  }

  @override
  Future<List<SyncRecord>> fetchCollection(String uid, String idToken, String collection, {String? sinceIso}) async {
    return store['$uid/$collection']?.values.toList() ?? const [];
  }

  @override
  Future<int> deleteAllUserDocs(String uid, String idToken, List<String> collections) async {
    var count = 0;
    for (final col in collections) {
      final key = '$uid/$col';
      count += store[key]?.length ?? 0;
      store.remove(key);
    }
    return count;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('5-bosqich: Offline-First + Cloud Sync testlari', () {
    test('1. Offline yozish va qayta ulanish', () async {
      final (_, prefs) = await mockPrefs({'g-email': 'ali@example.com'});
      final outbox = SyncOutbox(storage: MemoryOutboxStorage());
      final transport = _FakeTransport();
      final svc = CloudSyncService(
        prefs: prefs,
        outbox: outbox,
        transport: transport,
        authProvider: ({bool interactive = false}) async =>
            (uid: 'u1', idToken: 'tok', email: 'ali@example.com'),
      );
      addTearDown(svc.dispose);

      await svc.onConnectivityChanged(false);
      await svc.enqueueMutation(
        collection: 'tasks',
        docId: 't1',
        type: OutboxOpType.upsert,
        payload: {'title': 'Bomdod'},
      );
      expect(svc.state.phase, SyncPhase.offline);
      expect(svc.state.label, 'Offline: telefonda saqlanmoqda');
      expect(outbox.length, 1);
      expect(transport.appliedOps, isEmpty);

      await svc.onConnectivityChanged(true);
      expect(outbox.length, 0);
      expect(transport.appliedOps.length, 1);
      expect(svc.state.phase, SyncPhase.synced);
      expect(svc.state.label, 'Saqlangan va sinxronlangan');
    });

    test('4. Mehmondan akkauntga: 4 holat (bo‘sh/to‘la)', () {
      Map<String, dynamic> pack({List tasks = const [], int zikr = 0}) => {
            'u': 1,
            'data': {'tb': {'tables': []}, 'tasks': tasks, 'dates': []},
            'ls': <String, dynamic>{},
            'x': {'prefs': zikr > 0 ? {'zk-total': '$zikr'} : <String, dynamic>{}},
          };

      // bo'sh + bo'sh
      expect(SyncDataProbe.hasUserData(pack()), isFalse);
      // to'la + bo'sh
      expect(SyncDataProbe.hasUserData(pack(tasks: [{'id': '1', 't': 'A'}])), isTrue);
      // bo'sh + to'la
      expect(SyncDataProbe.hasUserData(pack(zikr: 33)), isTrue);
    });

    test('5. Chiqish lokalni o‘chirmaydi; boshqa akkauntda ogohlantirish beriladi', () async {
      final (_, prefs) = await mockPrefs({'g-email': 'ali@example.com'});
      final outbox = SyncOutbox(storage: MemoryOutboxStorage());
      final svc = CloudSyncService(
        prefs: prefs,
        outbox: outbox,
        transport: _FakeTransport(),
        authProvider: ({bool interactive = false}) async =>
            (uid: 'u1', idToken: 'tok', email: 'ali@example.com'),
      );
      addTearDown(svc.dispose);

      await svc.markLinked(email: 'ali@example.com', uid: 'u1');
      final localWithData = {
        'data': {'tasks': [{'id': '1', 't': 'Vazifa'}]},
        'ls': <String, dynamic>{},
        'x': {'prefs': <String, dynamic>{}},
      };

      final allowed = await svc.checkAccountSwitch('vali@example.com', localWithData);
      expect(allowed, isFalse);
      expect(svc.state.accountMismatch, isNotNull);
      expect(svc.state.accountMismatch!.previousEmail, 'ali@example.com');
      expect(svc.state.accountMismatch!.nextEmail, 'vali@example.com');

      await svc.onSignOut();
      expect(svc.state.linked, isFalse);
      expect(svc.state.phase, SyncPhase.guest);
    });

    test('6. Yarmida uzilgan sinxron va idempotent migratsiya', () async {
      final (_, prefs) = await mockPrefs({});
      final storage = MemoryOutboxStorage();
      final outbox = SyncOutbox(storage: storage);
      var backupCalls = 0;
      final migrator = LegacyMigrator(
        prefs,
        outbox,
        backupWriter: (_) async => backupCalls++,
      );
      final legacyPack = {
        'data': {
          'tb': {'tables': []},
          'tasks': [{'id': 't1', 't': 'Bir'}],
          'dates': [{'id': 'd1', 't': 'Sana'}],
        },
        'ls': <String, dynamic>{},
        'x': {'prefs': {'nd-memos': jsonEncode([{'id': 'm1'}])}},
      };

      final first = await migrator.migrateEnvelope(legacyPack);
      expect(first, greaterThanOrEqualTo(3));
      expect(backupCalls, 1);

      // Takror chaqirish idempotent (0 qaytadi, zaxira qayta olinmaydi).
      final second = await migrator.migrateEnvelope(legacyPack);
      expect(second, 0);
      expect(backupCalls, 1);

      // Yangi SyncOutbox instance diskdan davom ettiradi (yarmida uzilgan holat).
      final reloaded = SyncOutbox(storage: storage);
      await reloaded.ensureLoaded();
      expect(reloaded.length, first);
    });

    test('7. Bir operatsiya ikki marta yuborilishi (idempotency)', () async {
      final outbox = SyncOutbox(storage: MemoryOutboxStorage());
      await outbox.enqueue(
        collection: 'counters',
        docId: 'zikr_total',
        type: OutboxOpType.upsert,
        payload: {'delta': 33},
        opId: 'same-op-1',
      );
      await outbox.enqueue(
        collection: 'counters',
        docId: 'zikr_total',
        type: OutboxOpType.upsert,
        payload: {'delta': 33},
        opId: 'same-op-1',
      );
      expect(outbox.length, 1);
      await outbox.markDone('same-op-1');
      // Applied bo'lganidan keyin ham qayta qo'shilmaydi!
      await outbox.enqueue(
        collection: 'counters',
        docId: 'zikr_total',
        type: OutboxOpType.upsert,
        payload: {'delta': 33},
        opId: 'same-op-1',
      );
      expect(outbox.length, 0);
      expect(outbox.isApplied('same-op-1'), isTrue);
    });

    test('8. Akkauntni o‘chirish bulutdagi barcha kolleksiyalarni o‘chiradi', () async {
      final (_, prefs) = await mockPrefs({'g-email': 'ali@example.com'});
      final outbox = SyncOutbox(storage: MemoryOutboxStorage());
      final transport = _FakeTransport();
      final svc = CloudSyncService(
        prefs: prefs,
        outbox: outbox,
        transport: transport,
        authProvider: ({bool interactive = false}) async =>
            (uid: 'u1', idToken: 'tok', email: 'ali@example.com'),
      );
      addTearDown(svc.dispose);

      await svc.markLinked(email: 'ali@example.com', uid: 'u1');
      await svc.enqueueMutation(
        collection: 'tasks',
        docId: 't1',
        type: OutboxOpType.upsert,
        payload: {'t': 'A'},
      );
      await svc.flushNow();
      expect(transport.store['u1/tasks']?.length, 1);

      final deleted = await svc.deleteAllCloudData();
      expect(deleted, 1);
      expect(transport.store.containsKey('u1/tasks'), isFalse);
      expect(svc.state.linked, isFalse);
    });

    test('9. Timeout bo‘lsa navbat to‘xtaydi: har yozuv alohida kutilmaydi', () async {
      final (_, prefs) = await mockPrefs({'g-email': 'ali@example.com'});
      final outbox = SyncOutbox(storage: MemoryOutboxStorage());
      final transport = _FakeTransport()..timeout = true;
      final svc = CloudSyncService(
        prefs: prefs,
        outbox: outbox,
        transport: transport,
        authProvider: ({bool interactive = false}) async =>
            (uid: 'u1', idToken: 'tok', email: 'ali@example.com'),
      );
      addTearDown(svc.dispose);
      for (final id in ['t1', 't2', 't3']) {
        await outbox.enqueue(collection: 'tasks', docId: id, type: OutboxOpType.upsert, payload: {'t': id});
      }

      await svc.flushNow();

      expect(transport.calls, 1);
      expect(outbox.length, 3);
      expect(svc.state.phase, SyncPhase.offline);
    });
  });
}
