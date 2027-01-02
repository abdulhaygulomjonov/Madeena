import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/home/home_screen.dart';
import 'package:madeena_app/features/notifications/memo_store.dart';
import 'package:madeena_app/features/notifications/notif_service.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Servis + native chaqiruvlar jurnali. `sync()` native tomonga yuborilgan ro'yxatni qaytaradi.
  Future<({NotifService svc, PrefsStore prefs, List<MethodCall> log, Future<List<Map<String, dynamic>>> Function() sync})> setup({
    Map<String, Object> prefsInit = const {},
    Map<String, dynamic>? data,
    Map<String, Object?> native = const {},
  }) async {
    final log = <MethodCall>[];
    mockNative(native, log);
    final (_, prefs) = await mockPrefs(prefsInit);
    final svc = NotifService(NativeChannel(), memStore(prefs, data: data), prefs);
    return (
      svc: svc,
      prefs: prefs,
      log: log,
      sync: () async {
        await svc.syncAllNotifications();
        final call = log.lastWhere((c) => c.method == 'notifSync');
        return (jsonDecode((call.arguments as Map)['json'] as String) as List).cast<Map<String, dynamic>>();
      },
    );
  }

  List<Map<String, dynamic>> byCh(List<Map<String, dynamic>> l, String ch) => [for (final e in l) if (e['ch'] == ch) e];

  String iso(DateTime d) => TimelineItem.isoDay(d);
  DateTime today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  Map<String, dynamic> task({
    required String id,
    String time = '12:00',
    int rem = 30,
    int done = 0,
    String? date,
    int dur = 0,
    int pr = 0,
  }) =>
      {'id': id, 'sec': 'dhuhr', 't': 'Vazifa $id', 'u': time, 'rem': rem, 'x': done, 'pr': pr, 'dur': dur, if (date != null) 'dt': date};

  group('umumiy ro‘yxat', () {
    test('har bir yozuvda id, ts, ch, title, body bor va vaqt bo‘yicha saralangan', () async {
      final s = await setup(prefsInit: {'home-timeline': jsonEncode([task(id: 'a')])});
      final list = await s.sync();
      expect(list, isNotEmpty);
      for (final e in list) {
        expect(e['id'], isA<String>());
        expect(e['ts'], isA<int>());
        expect(e['ch'], isA<String>());
        expect(e['title'], isA<String>());
        expect(e['body'], isA<String>());
      }
      final ts = [for (final e in list) e['ts'] as int];
      expect(ts, [...ts]..sort());
      expect(list.map((e) => e['id']).toSet(), hasLength(list.length), reason: 'id lar noyob bo‘lishi kerak');
    });

    test('o‘tib ketgan vaqtlar rejalashtirilmaydi', () async {
      final s = await setup(prefsInit: {'home-timeline': jsonEncode([task(id: 'a')])});
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final e in await s.sync()) {
        expect(e['ts'] as int, greaterThan(now));
      }
    });
  });

  group('namoz bildirishnomalari', () {
    test('standart holatda 60 kunlik besh vaqt namoz (o‘tganlari tashqari)', () async {
      final s = await setup();
      final prayer = byCh(await s.sync(), 'prayer');
      expect(prayer.length, inInclusiveRange(295, 300));
      expect(prayer.first['title'], endsWith('namozi vaqti'));
      expect(prayer.first['body'], startsWith('Soat '));
    });

    test('prayer-notif-on o‘chiq bo‘lsa namoz bildirishnomasi yo‘q', () async {
      final s = await setup(prefsInit: {'prayer-notif-on': false});
      expect(byCh(await s.sync(), 'prayer'), isEmpty);
    });
  });

  group('sana eslatmalari', () {
    String dateStr(DateTime d) => iso(d);

    test('tugash vaqti = sana + vaqt - eslatma kunlari', () async {
      final target = today().add(const Duration(days: 20));
      final s = await setup(data: {
        'dates': [
          {'id': 7, 't': 'Tug‘ilgan kun', 'd': dateStr(target), 'rd': 2, 'rt': '08:30'},
        ],
      });
      final e = byCh(await s.sync(), 'dates').single;
      expect(e['id'], 'date_7');
      expect(e['title'], 'Tug‘ilgan kun');
      expect(e['body'], '2 kun qoldi');
      expect(e['ts'], DateTime(target.year, target.month, target.day, 8, 30).subtract(const Duration(days: 2)).millisecondsSinceEpoch);
    });

    test('rd = 0: shu kunning o‘zida, matn "Bugun"; vaqt berilmasa 09:00', () async {
      final target = today().add(const Duration(days: 5));
      final s = await setup(data: {
        'dates': [
          {'id': 1, 't': 'Imtihon', 'd': dateStr(target), 'rd': 0},
        ],
      });
      final e = byCh(await s.sync(), 'dates').single;
      expect(e['body'], 'Bugun');
      expect(e['ts'], DateTime(target.year, target.month, target.day, 9).millisecondsSinceEpoch);
    });

    test('o‘tib ketgan, eslatmasiz va noto‘g‘ri yozuvlar o‘tkazib yuboriladi', () async {
      final past = today().subtract(const Duration(days: 3));
      final future = today().add(const Duration(days: 9));
      final s = await setup(data: {
        'dates': [
          {'id': 1, 't': 'O‘tgan', 'd': dateStr(past), 'rd': 0},
          {'id': 2, 't': 'Eslatmasiz', 'd': dateStr(future)},
          {'id': 3, 't': 'Sanasiz', 'rd': 1},
          'matn',
          null,
          {'id': 4, 't': 'Yaroqli', 'd': dateStr(future), 'rd': 1},
        ],
      });
      final l = byCh(await s.sync(), 'dates');
      expect(l, hasLength(1));
      expect(l.single['id'], 'date_4');
    });
  });

  group('vazifa eslatmalari', () {
    test('bajarilmagan takroriy vazifa: bugundan 30 kungacha', () async {
      final s = await setup(prefsInit: {'home-timeline': jsonEncode([task(id: 'a')])});
      final l = byCh(await s.sync(), 'tasks');
      // 12:00 - 30 daq = 11:30: bugungi vaqt o‘tgan bo‘lsa 30, aks holda 31 ta.
      expect(l.length, inInclusiveRange(30, 31));
      expect(l.first['title'], 'Vazifa a');
      expect(l.first['body'], '30 daqiqadan so\'ng · 12:00');
    });

    test('bugun bajarilgan vazifa bugunga rejalanmaydi (30 ta qoladi)', () async {
      final s = await setup(prefsInit: {'home-timeline': jsonEncode([task(id: 'a', done: 1)])});
      expect(byCh(await s.sync(), 'tasks'), hasLength(30));
    });

    test('rem = 0: "Vaqti bo‘ldi" va tugash vaqti ko‘rsatiladi', () async {
      final s = await setup(prefsInit: {'home-timeline': jsonEncode([task(id: 'a', rem: 0, dur: 45, done: 1)])});
      final l = byCh(await s.sync(), 'tasks');
      expect(l.first['body'], 'Vaqti bo\'ldi · 12:00–12:45');
    });

    test('bir martalik (sanali) vazifa faqat o‘sha kuni', () async {
      final day = today().add(const Duration(days: 3));
      final s = await setup(prefsInit: {'home-timeline': jsonEncode([task(id: 'once', date: iso(day))])});
      final l = byCh(await s.sync(), 'tasks');
      expect(l, hasLength(1));
      expect(l.single['id'], 'tl_once_${iso(day)}');
    });

    test('eslatmasiz, vaqtsiz va namoz elementlari o‘tkazib yuboriladi', () async {
      final s = await setup(prefsInit: {
        'home-timeline': jsonEncode([
          task(id: 'norem', rem: -1),
          task(id: 'notime', time: ''),
          task(id: 'pray', pr: 1),
        ]),
      });
      expect(byCh(await s.sync(), 'tasks'), isEmpty);
    });

    test('buzilgan home-timeline ilovani yiqitmaydi, qolgan eslatmalar yuboriladi', () async {
      final s = await setup(prefsInit: {'home-timeline': '{bu json emas'});
      final l = await s.sync();
      expect(byCh(l, 'tasks'), isEmpty);
      expect(byCh(l, 'prayer'), isNotEmpty);
    });
  });

  group('maxsus bildirishnoma (memo)', () {
    test('yoqilgan eslatma 30 kun davomida har bir vaqtda', () async {
      final s = await setup(prefsInit: {'prayer-notif-on': false});
      final store = MemoStore(s.prefs);
      await store.upsert(const Memo(id: 0, text: '  Suv ichish  ', times: ['09:00', '21:00']));
      final l = byCh(await s.sync(), 'memo');
      expect(l.length, inInclusiveRange(59, 60));
      expect(l.first['title'], 'Eslatma');
      expect(l.first['body'], 'Suv ichish');
    });

    test('o‘chirilgan yoki matni bo‘sh eslatma yuborilmaydi', () async {
      final s = await setup(prefsInit: {'prayer-notif-on': false});
      final store = MemoStore(s.prefs);
      await store.upsert(const Memo(id: 0, text: 'Yashirin', times: ['10:00'], on: false));
      await store.upsert(const Memo(id: 0, text: '   ', times: ['11:00']));
      expect(byCh(await s.sync(), 'memo'), isEmpty);
    });
  });

  group('jonli namoz bildirishnomasi', () {
    test('enableOverride prefsga yoziladi va payload on=0 bo‘ladi; 30 kunlik ro‘yxat', () async {
      final s = await setup(native: const {'liveSync': 'on'});
      final res = await s.svc.syncLivePrayerNotification(enableOverride: false);
      expect(res, 'on');
      final call = s.log.lastWhere((c) => c.method == 'liveSync');
      final payload = jsonDecode((call.arguments as Map)['json'] as String) as Map<String, dynamic>;
      expect(payload['on'], 0);
      expect((payload['days'] as Map).length, 30);
      expect(payload['times'], isA<List>());
      expect(payload['days'], contains(iso(today())));
    });

    test('override berilmasa prefsdagi qiymat olinadi (standart: yoqiq)', () async {
      final s = await setup();
      await s.svc.syncLivePrayerNotification();
      final call = s.log.lastWhere((c) => c.method == 'liveSync');
      expect(jsonDecode((call.arguments as Map)['json'] as String)['on'], 1);
    });

    test('native javob bermasa "off" qaytadi', () async {
      final s = await setup();
      expect(await s.svc.syncLivePrayerNotification(), 'off');
    });

    test('sendTestNotification native natijani qaytaradi', () async {
      final a = await setup();
      expect(await a.svc.sendTestNotification(), isFalse);
      final b = await setup(native: const {'notifTest': true});
      expect(await b.svc.sendTestNotification(), isTrue);
    });
  });
}
