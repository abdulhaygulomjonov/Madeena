import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:madeena_app/features/library/content_service.dart';

import 'helpers/test_env.dart';

Map<String, Object?> _doc(String id, int order, {bool published = true}) => {
      'document': {
        'name': 'projects/p/databases/(default)/documents/daloil/$id',
        'fields': {
          'title': {'stringValue': 'T-$id'},
          'translation': {'stringValue': 'tr-$id'},
          'order': {'integerValue': '$order'},
          'published': {'booleanValue': published},
        },
      },
    };

/// `content_meta/version` ga [version], `runQuery` ga [pages] dan navbatdagisini qaytaradi.
MockClient _server(List<List<Object?>> pages, List<http.Request> log, {String version = 'v1'}) {
  var page = 0;
  return MockClient((req) async {
    log.add(req);
    if (req.method == 'GET') {
      return http.Response(
        jsonEncode({
          'fields': {
            'daloilUpdatedAt': {'timestampValue': version},
            'hadithsUpdatedAt': {'stringValue': version},
          },
        }),
        200,
      );
    }
    return http.Response(jsonEncode(page < pages.length ? pages[page++] : <Object?>[]), 200);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ContentService> service([Map<String, Object> initial = const {}]) async {
    final (_, prefs) = await mockPrefs(initial);
    return ContentService(prefs);
  }

  test('kesh: faqat e\'lon qilinganlar, tartib bo\'yicha', () async {
    final svc = await service({
      'g-daloil-cache': jsonEncode([
        {'id': 'b', 'order': 2, 'published': true},
        {'id': 'x', 'order': 0, 'published': false},
        {'id': 'a', 'order': 1, 'published': true},
      ]),
    });
    expect(svc.getCachedDaloil().map((e) => e.id), ['a', 'b']);
  });

  test('buzilgan kesh bo\'sh ro\'yxat qaytaradi', () async {
    final svc = await service({'g-daloil-cache': '{yaroqsiz', 'g-hadiths-cache': '5'});
    expect(svc.getCachedDaloil(), isEmpty);
    expect(svc.getCachedHadiths(), isEmpty);
  });

  test('yuklaydi, saqlaydi va versiya o\'zgarmasa qayta so\'ramaydi', () async {
    final svc = await service();
    final log = <http.Request>[];
    final client = _server([
      [_doc('b', 2), _doc('a', 1), _doc('x', 0, published: false)],
    ], log);
    await http.runWithClient(() async {
      final first = await svc.syncDaloil();
      expect(first.map((e) => e.id), ['a', 'b']);
      expect(first.first.translation, 'tr-a');

      final second = await svc.syncDaloil();
      expect(second.map((e) => e.id), ['a', 'b']);
    }, () => client);
    expect(log.where((r) => r.method == 'POST'), hasLength(1));
    expect(svc.getCachedDaloil(), hasLength(2));
  });

  test('force = true versiya bir xil bo\'lsa ham qayta yuklaydi', () async {
    final svc = await service();
    final log = <http.Request>[];
    final client = _server([
      [_doc('a', 1)],
      [_doc('a', 1), _doc('b', 2)],
    ], log);
    await http.runWithClient(() async {
      await svc.syncDaloil();
      expect(await svc.syncDaloil(force: true), hasLength(2));
    }, () => client);
  });

  test('100 tadan ko\'p hujjat sahifalab olinadi', () async {
    final svc = await service();
    final log = <http.Request>[];
    final client = _server([
      [for (var i = 0; i < 100; i++) _doc('d$i', i)],
      [_doc('d100', 100)],
    ], log);
    await http.runWithClient(() async {
      expect(await svc.syncHadiths(), hasLength(101));
    }, () => client);
    final posts = log.where((r) => r.method == 'POST').toList();
    expect(posts, hasLength(2));
    expect(posts.last.body, contains('"offset":100'));
  });

  test('server xatosi otiladi va eski kesh saqlanib qoladi', () async {
    final svc = await service({
      'g-daloil-cache': jsonEncode([
        {'id': 'a', 'order': 1, 'published': true},
      ]),
    });
    final client = MockClient((_) async => http.Response('', 500));
    await http.runWithClient(() async {
      await expectLater(svc.syncDaloil(), throwsException);
    }, () => client);
    expect(svc.getCachedDaloil(), hasLength(1));
  });
}
