import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/app.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_flow.dart';
import 'helpers/test_env.dart';

/// Butun ilova bo'ylab oqim (qurilmasiz, `flutter test` ichida).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> start(WidgetTester tester, SharedPreferences sp) async {
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        appDbProvider.overrideWithValue(FakeAppDb()),
      ],
      child: const MadeenaApp(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('vazifa bajariladi va ilova qayta ochilganda saqlanib qoladi', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final (sp, _) = await mockPrefs({
      'home-timeline': oneTask('Kitob'),
      'home-timeline-day': _today(),
      'tracker-prefs': '{"theme":"light"}',
    });

    await start(tester, sp);
    await tester.tap(find.text(StringsUz.tabTasks).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(UiStr.a11yBajarildi));
    await tester.pumpAndSettle();
    expect(sp.getString('home-timeline'), contains('"x":1'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
    await start(tester, sp);
    expect(sp.getString('home-timeline'), contains('"x":1'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}

String _today() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}
