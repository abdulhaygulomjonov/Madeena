import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  test('parallel ensureLoaded calls share one in-flight disk load', () async {
    final prefs = PrefsStore(await SharedPreferences.getInstance());
    final gate = Completer<Map<String, dynamic>?>();
    var loadCount = 0;
    final store = UnifiedStore(
      prefs,
      backupLoader: () {
        loadCount++;
        return gate.future;
      },
    );

    final first = store.ensureLoaded();
    final second = store.ensureLoaded();
    final third = store.ensureLoaded();

    expect(loadCount, 1);
    expect(store.isLoaded, isFalse);

    gate.complete({
      'app': 'sanalar-va-vazifalar',
      'v': 3,
      'u': 1,
      'data': {'tb': {'tags': [], 'tables': []}},
      'ls': {},
    });

    final results = await Future.wait([first, second, third]);
    expect(identical(results[0], results[1]), isTrue);
    expect(identical(results[1], results[2]), isTrue);
    expect(loadCount, 1);
    expect(store.isLoaded, isTrue);
  });

  test('failed load clears the in-flight future so a later call can retry', () async {
    final prefs = PrefsStore(await SharedPreferences.getInstance());
    var loadCount = 0;
    final store = UnifiedStore(
      prefs,
      backupLoader: () async {
        loadCount++;
        if (loadCount == 1) throw StateError('temporary read failure');
        return {
          'app': 'sanalar-va-vazifalar',
          'v': 3,
          'u': 2,
          'data': {'tb': {'tags': [], 'tables': []}},
          'ls': {},
        };
      },
    );

    final fallback = await store.ensureLoaded();
    expect(fallback['data'], isA<Map<String, dynamic>>());
    expect(loadCount, 1);

    await store.reloadFromDisk();
    expect(loadCount, 2);
    expect(store.isLoaded, isTrue);
  });
}
