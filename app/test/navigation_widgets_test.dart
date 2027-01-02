import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/core/widgets/madeena_icons.dart';
import 'package:madeena_app/core/widgets/timeline_glyph.dart';
import 'package:madeena_app/core/widgets/top_bar.dart';
import 'package:madeena_app/features/drawer_apps/app_drawer.dart';
import 'package:madeena_app/features/drawer_apps/apps_screen.dart';

import 'helpers/test_env.dart';

Future<ProviderContainer> _pump(WidgetTester tester, Widget child, [List<MethodCall>? log]) async {
  usePhoneView(tester);
  mockNative(const {}, log);
  final (sp, prefs) = await mockPrefs();
  await tester.pumpWidget(harness(sp: sp, store: memStore(prefs), child: child));
  await tester.pump();
  return ProviderScope.containerOf(tester.element(find.byWidget(child)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('yon menyu bo\'limlarni ochadi', (tester) async {
    final c = await _pump(tester, const AppDrawer());
    NavState nav() => c.read(navProvider);
    final apps = {
      StringsUz.titleDaloil: MiniApp.mut,
      StringsUz.titleTables: MiniApp.tables,
      StringsUz.titleActs: MiniApp.acts,
      UiStr.sZikrHisoblagich: MiniApp.zikr,
      StringsUz.titleDates: MiniApp.dates,
      UiStr.sKalkulyator: MiniApp.calculator,
      StringsUz.titleNotes: MiniApp.notes,
    };
    for (final e in apps.entries) {
      await tester.tap(find.text(e.key));
      await tester.pump();
      expect(nav().app, e.value, reason: e.key);
    }
    await tester.tap(find.text(StringsUz.titleSettings));
    await tester.pump();
    expect(nav().tab, MainTab.settings);
    expect(find.text(StringsUz.titleApps), findsNothing);
    expect(find.text(UiStr.sBildirishnomalar), findsNothing);
  });

  testWidgets('ilovalar ekrani: mini ilova va tashqi sayt', (tester) async {
    final log = <MethodCall>[];
    final c = await _pump(tester, const AppsScreen(), log);
    await tester.tap(find.text(StringsUz.titleCalendar));
    await tester.pump();
    expect(c.read(navProvider).app, MiniApp.calendar);
    await tester.tap(find.text('Tibbul qulub'));
    await tester.pump();
    final call = log.singleWhere((m) => m.method == 'openSite');
    expect((call.arguments as Map)['url'], contains('Tibbul-qulub'));
  });

  testWidgets('yuqori panel: menyu, jadval va orqaga', (tester) async {
    final c = await _pump(tester, const AppTopBar());
    NavState nav() => c.read(navProvider);
    expect(find.text(StringsUz.tabHome), findsOneWidget);
    await tester.tap(find.byTooltip(UiStr.sMenyu));
    await tester.pump();
    expect(nav().drawerOpen, isTrue);
    await tester.tap(find.text('Jadval'));
    await tester.pumpAndSettle();
    expect(nav().app, MiniApp.acts);
    expect(find.text(StringsUz.titleActs), findsOneWidget);
    await tester.tap(find.byTooltip(UiStr.a11yOrqaga));
    await tester.pumpAndSettle();
    expect(nav().tab, MainTab.home);
  });

  testWidgets('barcha ikonkalar xatosiz chiziladi', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Wrap(children: [
          for (final g in MadeenaGlyph.values) MadeenaIcon(g),
          const TimelineGlyph(color: Colors.black),
        ]),
      ),
    ));
    expect(find.byType(MadeenaIcon), findsNWidgets(MadeenaGlyph.values.length));
    expect(tester.takeException(), isNull);
  });
}
