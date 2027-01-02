import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/record_sync.dart';
import 'package:madeena_app/core/cloud/sync_models.dart';
import 'package:madeena_app/core/cloud/sync_outbox.dart';

class _Server {
  final docs = <String, SyncRecord>{};
  var clock = 0;

  void put(SyncOutboxOp op) {
    clock++;
    docs['${op.collection}/${op.docId}'] = SyncRecord(
      id: op.docId,
      collection: op.collection,
      payload: op.payload,
      serverUpdatedAtMs: clock,
      deletedAtMs: op.type == OutboxOpType.delete ? clock : null,
      deviceId: op.deviceId,
      lastOpId: op.opId,
    );
  }

  List<SyncRecord> list(String col) => docs.values.where((d) => d.collection == col).toList()
    ..sort((a, b) => a.serverUpdatedAtMs.compareTo(b.serverUpdatedAtMs));
}

class _Device {
  _Device(this.server);

  final _Server server;
  final outbox = SyncOutbox(storage: MemoryOutboxStorage());
  late final sync = RecordSync(outbox: outbox, storage: MemoryOutboxStorage());
  Map<String, dynamic> pack = {
    'data': <String, dynamic>{'tasks': <dynamic>[]},
    'ls': <String, dynamic>{},
    'x': <String, dynamic>{'prefs': <String, dynamic>{}},
  };

  var busy = false;
  var online = true;
  var writes = 0;

  List<dynamic> get tasks => pack['data']['tasks'] as List;
  Map get prefs => pack['x']['prefs'] as Map;

  Future<bool> run({bool recovered = false}) => sync.run(
        recovered: recovered,
        uid: 'u1',
        fetch: (col, since) async => server.list(col),
        flush: () async {
          if (!online) return;
          for (final op in outbox.ops.toList()) {
            server.put(op);
            await outbox.markDone(op.opId);
          }
        },
        read: () async => jsonDecode(jsonEncode(pack)) as Map<String, dynamic>,
        write: (next, _, __) async {
          if (busy) return false;
          writes++;
          pack = next;
          return true;
        },
      );
}

void main() {
  test('faqat shu telefonga tegishli kalitlar bulutga yuborilmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    a.prefs['db-test'] = 'Muvaffaqiyatli';
    a.prefs['grid-pos-7-y'] = 120.0;
    await a.run();
    expect(server.docs.values.where((d) => d.id.startsWith('pref-db-test')), isEmpty);
    expect(server.docs.values.where((d) => d.id.startsWith('pref-grid-pos-')), isEmpty);
  });

  test('o‘zgarish bo‘lmasa sinxron telefonga hech narsa yozmaydi', () async {
    final a = _Device(_Server());
    a.tasks.add({'id': 't1', 't': 'Vazifa'});
    await a.run();
    a.writes = 0;
    await a.run();
    await a.run();
    expect(a.writes, 0);
  });

  test('profil rasmi Firestore orqali boradi va o‘chirilishi ham yetib boradi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    final photo = {'ext': '.jpg', 'b64': 'AAAA'};
    a.pack['x']['avatar'] = photo;
    b.pack['x']['avatar'] = null; // yangi qurilmada rasm yo‘q
    await a.run();
    await b.run();
    expect(b.pack['x']['avatar'], photo);

    a.pack['x']['avatar'] = null;
    await a.run();
    await b.run();
    expect((b.pack['x']['avatar'] as Map?)?['b64'], isNull);
  });

  test('rasmsiz qurilma bulutda rasm yo‘qligida o‘z rasmini saqlaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.pack['x']['avatar'] = null;
    b.pack['x']['avatar'] = {'ext': '.jpg', 'b64': 'BBBB'};
    await a.run();
    await b.run();
    await a.run();
    expect((b.pack['x']['avatar'] as Map)['b64'], 'BBBB');
    expect((a.pack['x']['avatar'] as Map)['b64'], 'BBBB');
  });

  for (final kept in [0, 5]) {
    test('tiklangan baza ($kept ta eski yozuv) bulutni o‘chirmaydi, undan tiklanadi', () async {
      final server = _Server();
      final a = _Device(server);
      for (var i = 0; i < 12; i++) {
        a.tasks.add({'id': '$i', 't': 'T$i'});
      }
      await a.run();

      a.tasks.removeRange(kept, a.tasks.length); // buzilgan yoki eski nusxa
      await a.run(recovered: true);

      expect(a.tasks.length, 12);
      final fresh = _Device(server);
      await fresh.run();
      expect(fresh.tasks.length, 12);
    });
  }

  test('yozuv ikkinchi qurilmaga boradi, o‘chirilgani qaytib kelmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.tasks.add({'id': '1', 't': 'A'});
    await a.run();
    await b.run();
    expect(b.tasks.length, 1);

    a.tasks.clear();
    await a.run();
    await b.run();
    expect(b.tasks, isEmpty);
    await a.run();
    expect(a.tasks, isEmpty);
  });

  test('ikki qurilmadagi zikr qo‘shiladi va takroran qo‘shilmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.prefs['zk-total'] = '100';
    await a.run();
    await b.run();
    expect(b.prefs['zk-total'], '100');

    a.prefs['zk-total'] = '110';
    b.prefs['zk-total'] = '105';
    await a.run();
    await b.run();
    await a.run();
    await b.run();
    expect(a.prefs['zk-total'], '115');
    expect(b.prefs['zk-total'], '115');
  });


  test('alohida zikrlar qurilmalar orasida alohida jamlanadi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.prefs['zk-per-own'] = jsonEncode({'Subhanalloh': 10, 'Alhamdulillah': 3});
    await a.run();
    await b.run();
    var totals = jsonDecode(b.prefs['zk-per-count'] as String) as Map;
    expect(totals['Subhanalloh'], 10);
    expect(totals['Alhamdulillah'], 3);

    b.prefs['zk-per-own'] = jsonEncode({'Subhanalloh': 5, 'Alhamdulillah': 7});
    await b.run();
    await a.run();
    totals = jsonDecode(a.prefs['zk-per-count'] as String) as Map;
    expect(totals['Subhanalloh'], 15);
    expect(totals['Alhamdulillah'], 10);
  });

  test('zikr reset generation eski qurilma hisoblarini qayta qo‘shmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.prefs['zk-total'] = '100';
    a.prefs['zk-per-own'] = jsonEncode({'Subhanalloh': 100});
    await a.run();
    await b.run();
    expect(b.prefs['zk-total'], '100');

    // B qurilmasi global hisobni nolga tushiradi va yangi avlodni so'raydi.
    b.prefs['zk-total'] = '0';
    b.prefs['zk-reset-request'] = '${DateTime.now().millisecondsSinceEpoch}';
    b.prefs['zk-pending'] = '0';
    b.prefs['zk-per-own'] = '{}';
    b.prefs['zk-per-pending'] = '{}';
    await b.run();
    expect(b.prefs['zk-total'], '0');

    // A qayta ulanganda eski 100 ta hisobni qayta kiritmasligi kerak.
    await a.run();
    expect(a.prefs['zk-total'], '0');

    // Resetdan keyingi offline sanash yangi avlodga qo'shiladi.
    a.prefs['zk-total'] = '3';
    a.prefs['zk-pending'] = '3';
    a.prefs['zk-per-own'] = jsonEncode({'Subhanalloh': 3});
    a.prefs['zk-per-pending'] = jsonEncode({'Subhanalloh': 3});
    await a.run();
    await b.run();
    expect(a.prefs['zk-total'], '3');
    expect(b.prefs['zk-total'], '3');
    final perZikr = jsonDecode(b.prefs['zk-per-count'] as String) as Map;
    expect(perZikr['Subhanalloh'], 3);
  });

  test('buzilgan shadow xavfsiz tiklanadi va bulut yozuvlari o‘chirilmaydi', () async {
    final server = _Server();
    final seed = _Device(server);
    seed.tasks.add({'id': 'safe', 't': 'Bulutdagi yozuv'});
    await seed.run();

    final brokenStorage = MemoryOutboxStorage();
    await brokenStorage.write('{broken-json');
    final outbox = SyncOutbox(storage: MemoryOutboxStorage());
    final sync = RecordSync(outbox: outbox, storage: brokenStorage);
    var local = <String, dynamic>{
      'data': <String, dynamic>{'tasks': <dynamic>[]},
      'ls': <String, dynamic>{},
      'x': <String, dynamic>{'prefs': <String, dynamic>{}},
    };
    await sync.run(
      uid: 'u1',
      fetch: (col, since) async => server.list(col),
      flush: () async {
        for (final op in outbox.ops.toList()) {
          server.put(op);
          await outbox.markDone(op.opId);
        }
      },
      read: () async => jsonDecode(jsonEncode(local)) as Map<String, dynamic>,
      write: (next, _, __) async { local = next; return true; },
    );
    expect((local['data']['tasks'] as List).length, 1);
    expect(jsonDecode((await brokenStorage.read())!)['uid'], 'u1');
  });

  test('parallel matn tahrirlarining nusxasi sync-conflicts da saqlanadi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.tasks.add({'id': 'c1', 't': 'Boshlang‘ich'});
    await a.run();
    await b.run();
    a.tasks[0]['t'] = 'Telefon A';
    b.tasks[0]['t'] = 'Telefon B';
    await a.run();
    await b.run();
    expect(b.prefs['sync-conflicts'], isA<String>());
    final archive = jsonDecode(b.prefs['sync-conflicts'] as String) as List;
    expect(archive, isNotEmpty);
    expect(archive.last, contains('local'));
    expect(archive.last, contains('remote'));
  });

  test('yangi telefonning standart sozlamasi bulutdagini bosib ketmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.prefs['nd-shop'] = jsonEncode({'own': ['c:h1', 'c:h5'], 'spent': 40});
    await a.run();
    b.prefs['nd-shop'] = jsonEncode({'own': ['c:h1', 'i:0']});
    await b.run();
    final shop = jsonDecode(b.prefs['nd-shop'] as String) as Map;
    expect(shop['spent'], 40);
    expect(shop['own'], containsAll(['c:h1', 'c:h5', 'i:0']));
  });

  test('uzilgan navbat o‘chirilgan yozuvni qaytarmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.tasks.add({'id': '1', 't': 'A'});
    await a.run();
    await b.run();
    b.tasks[0] = {'id': '1', 't': 'B'};
    b.online = false;
    await b.run(); // tahrir navbatda qoldi
    a.tasks.clear();
    await a.run();
    b.online = true;
    await b.run();
    expect(b.tasks, isEmpty);
    expect(server.docs['tasks/tasks-1']!.isDeleted, isTrue);
  });

  test('qo‘llab bo‘lmasa keyingi siklda qayta olinadi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.tasks.add({'id': '1', 't': 'A'});
    await a.run();
    b.busy = true;
    expect(await b.run(), isFalse);
    b.busy = false;
    await b.run();
    expect(b.tasks.length, 1);
  });

  test('ikki qurilma jurnalning turli kunlarini belgilasa ikkalasi ham qoladi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.pack['data']['log'] = <String, dynamic>{'d0': 1};
    await a.run();
    await b.run();
    a.pack['data']['log']['d1'] = 1;
    b.pack['data']['log']['d2'] = 1;
    await a.run();
    await b.run();
    await a.run();
    expect((a.pack['data']['log'] as Map).keys, containsAll(['d0', 'd1', 'd2']));
    expect((b.pack['data']['log'] as Map).keys, containsAll(['d0', 'd1', 'd2']));
  });

  test('ikki qurilmadagi yulduz sarfi qo‘shiladi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.prefs['nd-shop'] = jsonEncode({'own': ['c:h1'], 'spent': 10});
    await a.run();
    await b.run();
    a.prefs['nd-shop'] = jsonEncode({'own': ['c:h1', 'c:h2'], 'spent': 30});
    b.prefs['nd-shop'] = jsonEncode({'own': ['c:h1', 'c:h3'], 'spent': 40});
    await a.run();
    await b.run();
    final shop = jsonDecode(b.prefs['nd-shop'] as String) as Map;
    expect(shop['spent'], 60);
    expect(shop['own'], containsAll(['c:h1', 'c:h2', 'c:h3']));
  });

  test('jadvalda o‘chirilgan qator ziddiyatda qaytib kelmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.pack['data']['tb'] = <String, dynamic>{
      'tables': [
        {
          'id': 1,
          'n': 'T',
          'rows': [
            {'id': 1},
            {'id': 2},
          ],
        },
      ],
    };
    await a.run();
    await b.run();
    (a.pack['data']['tb']['tables'][0]['rows'] as List).removeAt(0);
    b.pack['data']['tb']['tables'][0]['n'] = 'Yangi';
    await a.run();
    await b.run();
    final table = b.pack['data']['tb']['tables'][0] as Map;
    expect(table['n'], 'Yangi');
    expect((table['rows'] as List).map((r) => (r as Map)['id']), [2]);
  });

  Map<String, dynamic> table(int count, {String cell = ''}) => <String, dynamic>{
        'tables': [
          {
            'id': 1,
            'n': 'T',
            'rows': [
              for (var i = 0; i < count; i++)
                {
                  'id': i,
                  'v': {'1': cell},
                },
            ],
          },
        ],
      };

  List<dynamic> rowsOf(_Device d) => d.pack['data']['tb']['tables'][0]['rows'] as List;

  test('katta jadval qatorma-qator to‘liq va tartib bilan boradi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.pack['data']['tb'] = table(500, cell: 'x' * 2000); // jami 900 KB dan katta
    await a.run();
    expect(a.sync.skipped, 0);
    await b.run();
    expect(rowsOf(b).map((r) => (r as Map)['id']), List.generate(500, (i) => i));
  });

  test('ikki qurilmada turli qatorlar o‘zgarsa ikkalasi ham qoladi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.pack['data']['tb'] = table(2);
    await a.run();
    await b.run();
    rowsOf(a)[0]['v']['1'] = 'A';
    rowsOf(b)[1]['v']['1'] = 'B';
    await a.run();
    await b.run();
    await a.run();
    for (final d in [a, b]) {
      expect(rowsOf(d).map((r) => (r as Map)['v']['1']), ['A', 'B']);
    }
  });

  test('eski ko‘rinishdagi bulut jadvali qatorlarga ajratiladi', () async {
    final server = _Server();
    final old = table(3)['tables'][0];
    server.put(SyncOutboxOp(
      opId: 'o1',
      collection: 'tables',
      docId: 'tbl-1',
      type: OutboxOpType.upsert,
      payload: {'j': jsonEncode(old)},
      deviceId: 'eski',
      createdSeq: 1,
    ));
    final a = _Device(server);
    await a.run();
    expect(rowsOf(a).length, 3);
    final b = _Device(server);
    await b.run();
    expect(rowsOf(b).length, 3);
    expect((jsonDecode(server.docs['tables/tbl-1']!.payload['j'] as String) as Map).containsKey('rows'), isFalse);
  });

  test('qatori ko‘p jadvalni o‘chirish sinxronni to‘xtatmaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.pack['data']['tb'] = table(100);
    await a.run();
    await b.run();
    a.pack['data']['tb'] = <String, dynamic>{'tables': <dynamic>[]};
    await a.run();
    await b.run();
    expect(b.pack['data']['tb']['tables'], isEmpty);
  });

  test('birinchi sinxronda kutilayotgan zikr ikki marta qo‘shilmaydi', () async {
    final a = _Device(_Server());
    a.prefs['zk-total'] = '10';
    a.prefs['zk-pending'] = '10';
    await a.run();
    expect(a.prefs['zk-total'], '10');
  });

  test('yuborishda uzilish boshqa qurilma hissasini takrorlamaydi', () async {
    final server = _Server();
    final a = _Device(server);
    final b = _Device(server);
    a.prefs['zk-total'] = '10';
    await a.run();
    await b.run();
    b.prefs['zk-total'] = '15';
    await b.run();
    await expectLater(
      a.sync.run(
        uid: 'u1',
        fetch: (col, since) async => server.list(col),
        flush: () async => throw StateError('ilova yopildi'),
        read: () async => jsonDecode(jsonEncode(a.pack)) as Map<String, dynamic>,
        write: (next, _, __) async {
          a.pack = next;
          return true;
        },
      ),
      throwsStateError,
    );
    await a.run();
    expect(a.prefs['zk-total'], '15');
  });

  test('holat fayli yo‘qolsa resetdan keyingi hissa saqlanadi', () async {
    final server = _Server();
    final a = _Device(server);
    await a.run();
    a.prefs['zk-reset-request'] = '${DateTime.now().millisecondsSinceEpoch}';
    await a.run();
    a.prefs['zk-total'] = '7';
    a.prefs['zk-pending'] = '7';
    await a.run();
    await a.sync.reset();
    await a.run();
    expect(a.prefs['zk-total'], '7');
  });
}
