import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/extras_sync.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(ExtrasSync, PrefsStore)> make([Map<String, Object> initial = const {}]) async {
    final (_, prefs) = await mockPrefs(initial);
    return (ExtrasSync(NativeChannel(), prefs, (k) => k == 'g-email'), prefs);
  }

  File tempFile(String name, int size) {
    final dir = Directory.systemTemp.createTempSync('madeena_extras_');
    addTearDown(() => dir.deleteSync(recursive: true));
    return File('${dir.path}/$name')..writeAsBytesSync(List.filled(size, 7));
  }

  test('snapshot: mahalliy va yashirin kalitlar kirmaydi', () async {
    mockNative({'getKeep': true, 'getLockScr': false, 'astGet': '{"init":1,"on":true}'});
    final (sync, _) = await make({
      'profile-name': 'Ali',
      'tracker-nav': 'home',
      'g-email': 'a@b.uz',
    });
    final s = await sync.snapshot();
    expect(s['prefs'], {'profile-name': 'Ali'});
    expect(s['avatar'], isNull);
    final native = s['native'] as Map;
    expect(native['keep'], true);
    expect(native['lockScr'], false);
    expect((native['ast'] as Map)['on'], true);
  });

  test('snapshot: kichik rasm yuboriladi, katta rasm yuborilmaydi', () async {
    mockNative();
    final small = tempFile('a.png', 10);
    final (sync, prefs) = await make({'profile-avatar': small.path});
    final avatar = (await sync.snapshot())['avatar'] as Map;
    expect(avatar['ext'], '.png');
    expect(base64Decode(avatar['b64'] as String), hasLength(10));

    final big = tempFile('b.png', ExtrasSync.maxAvatarBytes + 1);
    await prefs.setString('profile-avatar', big.path);
    expect((await sync.snapshot())['avatar'], isNull);
  });

  test('fingerprint bir xil ma\'lumotda bir xil', () {
    expect(ExtrasSync.fingerprint({'a': 1}), ExtrasSync.fingerprint({'a': 1}));
    expect(ExtrasSync.fingerprint({'a': 1}), isNot(ExtrasSync.fingerprint({'a': 2})));
  });

  test('restore: yurib turgan taymer tozalanadi, mahalliy kalit yozilmaydi', () async {
    mockNative();
    final (sync, prefs) = await make();
    await sync.restore({
      'prefs': {
        'nd-v1': '{"run":{"end":1},"x":2}',
        'tracker-nav': 'focus',
        'g-email': 'a@b.uz',
      },
    });
    expect(jsonDecode(prefs.getString('nd-v1')!), {'run': null, 'x': 2});
    expect(prefs.getString('tracker-nav'), isNull);
    expect(prefs.getString('g-email'), isNull);
  });

  test('restore: rasm yoziladi, keyin null kelsa o\'chiriladi', () async {
    mockNative();
    mockPathProvider();
    final (sync, prefs) = await make();
    await sync.restore({
      'avatar': {
        'ext': '/../x',
        'b64': base64Encode([1, 2, 3]),
      },
    });
    final path = prefs.getString('profile-avatar')!;
    expect(path, endsWith('.jpg'));
    expect(File(path).readAsBytesSync(), [1, 2, 3]);

    await sync.restore({'avatar': null});
    expect(prefs.getString('profile-avatar'), isNull);
    expect(File(path).existsSync(), isFalse);
  });

  test('restore: Android sozlamalari native tomonga uzatiladi', () async {
    final log = <MethodCall>[];
    mockNative(const {}, log);
    final (sync, _) = await make();
    await sync.restore({
      'native': {
        'keep': true,
        'lockScr': false,
        'ast': {'on': true},
      },
    });
    expect(log.map((c) => c.method), ['setKeep', 'setLockScr', 'astSet']);
  });
}
