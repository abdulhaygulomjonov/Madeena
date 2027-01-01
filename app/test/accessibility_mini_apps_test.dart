import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/app.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/widgets/bottom_nav.dart';

import 'helpers/test_env.dart';

void main() {
  testWidgets('mini ilovalar 360x800, shrift 1.3x da toshib ketmaydi', (tester) async {
    final (sp, _) = await mockPrefs();
    mockNative();
    mockPathProvider();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        appDbProvider.overrideWithValue(FakeAppDb()),
      ],
      child: const MadeenaApp(),
    ));
    await tester.pump(const Duration(seconds: 3));

    final nav = ProviderScope.containerOf(tester.element(find.byType(AppBottomNav))).read(navProvider.notifier);
    final bad = <String>[];
    for (final app in MiniApp.values) {
      if (app == MiniApp.none) continue;
      nav.openApp(app);
      await tester.pump(const Duration(seconds: 1));
      final error = tester.takeException();
      if (error != null) bad.add('$app: $error');
    }
    expect(bad, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 15));
  });
}
