import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/features/tasks/tasks_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/app_flow.dart';
import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> pump(
    WidgetTester tester, {
    Map<String, Object> init = const {},
    Map<String, dynamic>? data,
  }) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    mockNative();
    final (sp, prefs) = await mockPrefs(init);
    await tester.pumpWidget(harness(
      sp: sp,
      store: memStore(prefs, data: data),
      child: const TasksScreen(),
      overrides: [appDbProvider.overrideWithValue(FakeAppDb())],
    ));
    await tester.pumpAndSettle();
    return sp;
  }

  testWidgets('vazifa yo‘q bo‘lsa tushuntirish chiqadi', (tester) async {
    await pump(tester);
    expect(find.text('Bugun vazifa yo’q'), findsOneWidget);
  });

  testWidgets('bajarildi deb belgilash saqlanadi', (tester) async {
    final sp = await pump(tester, init: {'home-timeline': oneTask('Kitob')});
    await tester.tap(find.byTooltip(UiStr.a11yBajarildi));
    await tester.pumpAndSettle();
    expect(sp.getString('home-timeline'), contains('"x":1'));
    expect(find.text('Barchasi bajarildi!'), findsOneWidget);
  });

  testWidgets('o‘chirish vazifani ro‘yxatdan olib tashlaydi', (tester) async {
    await pump(tester, init: {'home-timeline': oneTask('Kitob')});
    await tester.tap(find.byTooltip(UiStr.sOchirish));
    await tester.pumpAndSettle();
    expect(find.text('Kitob'), findsNothing);
  });

  testWidgets('"Bajarilgan" filtri bajarilmaganlarni yashiradi', (tester) async {
    await pump(tester, init: {'home-timeline': oneTask('Kitob')});
    await tester.tap(find.text(StringsUz.tasksDone));
    await tester.pumpAndSettle();
    expect(find.text('Kitob'), findsNothing);
  });

  testWidgets('eski data[tasks] bir marta Timeline’ga ko‘chiriladi', (tester) async {
    final sp = await pump(tester, data: {
      'tasks': [
        {'t': 'Eski vazifa', 'g': [1]},
      ],
    });
    expect(find.text('Eski vazifa'), findsOneWidget);
    expect(sp.getString('tasks-to-tl'), '1');
  });
}
