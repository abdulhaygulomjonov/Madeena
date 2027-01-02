import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/migration_service.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';

class _FakeAppDb extends AppDb {
  final Map<String, String> kv = {};
  @override
  Future<void> putBlob(String key, dynamic value) async {
    kv[key] = value is String ? value : jsonEncode(value);
  }

  @override
  Future<String?> getBlob(String key) async => kv[key];
}

class _FakeNativeChannel extends NativeChannel {
  @override
  Future<bool> getKeep() async => true;
  @override
  Future<void> setKeep(bool on) async {}
  @override
  Future<bool> getLockScr() async => false;
  @override
  Future<void> setLockScr(bool on) async {}
  @override
  Future<String> astGet() async => '{"init":0}';
  @override
  Future<void> astSet(String json) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    final tmpDir = await Directory.systemTemp.createTemp('madeena_exp_imp_');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return tmpDir.path;
      }
      return tmpDir.path;
    });
  });

  test('eksport -> toza holat -> import: jadval, sana, vazifa, sozlama tiklanadi; PIN va email faylda yoq', () async {
    SharedPreferences.setMockInitialValues({
      'tracker-auth': 'hashed_pin_secret_123',
      'g-email': 'secret.user@example.com',
      'g-name': 'Secret User',
      'g-d': '0',
      'tracker-prefs': jsonEncode(const UserPrefs(theme: 'dark', sound: false).toJson()),
    });
    final sp1 = await SharedPreferences.getInstance();
    final prefs1 = PrefsStore(sp1);
    Map<String, dynamic>? savedEnv;
    final store1 = UnifiedStore(prefs1, backupLoader: () async => savedEnv);
    await store1.ensureLoaded();
    await store1.mutateData((d) {
      d['tb'] = {
        'tags': ['Ish'],
        'tables': [
          {
            'id': 1,
            'n': 'Kunlik jadval',
            'cols': [
              {'id': 'c1', 'n': 'Amal', 't': 'text'},
            ],
            'rows': [
              {'id': 'r1', 'v': {'c1': 'Mutolaa'}},
            ],
          }
        ],
        'open': 0,
      };
      d['dates'] = [
        {'id': 10, 't': 'Muhim sana', 'd': '2026-12-20'},
      ];
      d['tasks'] = [
        {'id': 20, 't': 'Kitob oqish', 'done': false},
      ];
    });
    savedEnv = store1.env;

    final mig1 = MigrationService(_FakeAppDb(), prefs1, store1, _FakeNativeChannel());
    final exported = await mig1.exportSnapshotJson();

    // Eksportda PIN, email va g-* kalitlar bo'lmasligi shart.
    expect(exported, isNot(contains('hashed_pin_secret_123')));
    expect(exported, isNot(contains('secret.user@example.com')));
    expect(exported, isNot(contains('"tracker-auth"')));
    expect(exported, isNot(contains('"g-email"')));

    final decoded = jsonDecode(exported) as Map<String, dynamic>;
    expect(decoded['v'], 3);
    expect(decoded['app'], 'sanalar-va-vazifalar');
    expect(decoded['data'], isA<Map>());
    expect(decoded['ls'], isA<Map>());
    expect(decoded['x'], isA<Map>());

    // Toza holatda (boshqa PIN bilan) import qilish:
    SharedPreferences.setMockInitialValues({
      'tracker-auth': 'new_device_pin_999',
    });
    final sp2 = await SharedPreferences.getInstance();
    final prefs2 = PrefsStore(sp2);
    final store2 = UnifiedStore(prefs2, backupLoader: () async => null);
    final mig2 = MigrationService(_FakeAppDb(), prefs2, store2, _FakeNativeChannel());

    final count = await mig2.importSnapshotJson(exported);
    expect(count, greaterThan(0));

    // Jadval, sana, vazifa, sozlama tiklanganini tekshirish
    final tables = (store2.data['tb'] as Map)['tables'] as List;
    expect(tables.length, 1);
    expect(tables.first['n'], 'Kunlik jadval');
    expect((store2.data['dates'] as List).first['t'], 'Muhim sana');
    expect((store2.data['tasks'] as List).first['t'], 'Kitob oqish');
    expect(prefs2.loadPrefs().theme, 'dark');
    expect(prefs2.loadPrefs().sound, false);

    // Joriy PIN o'zgarmagan va g-d=1 belgilangan
    expect(prefs2.getString('tracker-auth'), 'new_device_pin_999');
    expect(prefs2.getString('g-d'), '1');
  });

  test('eski v2 format importi mavjud jadvallarni boshatmaydi', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final prefs = PrefsStore(sp);
    final store = UnifiedStore(prefs, backupLoader: () async => null);
    await store.ensureLoaded();
    await store.mutateData((d) {
      d['tb'] = {
        'tags': [],
        'tables': [
          {'id': 99, 'n': 'Saqlangan jadval', 'cols': [], 'rows': []}
        ],
        'open': 0,
      };
    });

    final mig = MigrationService(_FakeAppDb(), prefs, store, _FakeNativeChannel());
    final legacyV2 = jsonEncode({
      'v': 2,
      'ts': 1700000000000,
      'ls': {
        'tracker-prefs': jsonEncode(const UserPrefs(theme: 'light').toJson()),
        'tracker-auth': 'should_be_ignored',
      },
    });
    await mig.importSnapshotJson(legacyV2);
    final loadedTables = (store.data['tb'] as Map)['tables'] as List;
    expect(loadedTables.length, 1);
    expect((loadedTables.first as Map)['n'], 'Saqlangan jadval');
    expect(prefs.getString('tracker-auth'), isNull);
  });
}
