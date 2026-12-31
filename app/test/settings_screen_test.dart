import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> pump(
    WidgetTester tester, {
    Map<String, Object> init = const {},
    List<MethodCall>? log,
  }) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    mockNative(const {}, log);
    final (sp, prefs) = await mockPrefs(init);
    await tester.pumpWidget(harness(sp: sp, store: memStore(prefs), child: const SettingsScreen()));
    await tester.pumpAndSettle();
    return sp;
  }

  testWidgets('akkauntsiz: mehmon kartasi va Google tugmasi', (tester) async {
    await pump(tester);
    expect(find.text(UiStr.sGoogleBilanKirish), findsOneWidget);
    expect(find.text(UiStr.sChiqish), findsNothing);
  });

  testWidgets('ulangan akkaunt: email va chiqish tugmasi', (tester) async {
    await pump(tester, init: {'g-email': 'ali@example.com'});
    expect(find.text('ali@example.com'), findsWidgets);
    expect(find.text(UiStr.sChiqish), findsOneWidget);
    expect(find.text(UiStr.sGoogleBilanKirish), findsNothing);
  });

  testWidgets('chiqishni bekor qilish akkauntni saqlaydi', (tester) async {
    final sp = await pump(tester, init: {'g-email': 'ali@example.com'});
    await tester.tap(find.text(UiStr.sChiqish));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UiStr.sBekor));
    await tester.pumpAndSettle();
    expect(sp.getString('g-email'), 'ali@example.com');
  });

  testWidgets('PIN holati ko‘rsatiladi', (tester) async {
    await pump(tester, init: {'tracker-auth': 'x'});
    final row = find.ancestor(of: find.text(UiStr.sPinQulf), matching: find.byType(ListTile));
    expect(find.descendant(of: row, matching: find.text('Yoqilgan')), findsOneWidget);
  });

  testWidgets('mavzu tanlash saqlanadi', (tester) async {
    final sp = await pump(tester);
    await tester.tap(find.text(StringsUz.prefTheme));
    await tester.pumpAndSettle();
    await tester.tap(find.text(StringsUz.prefThemeDark));
    await tester.pumpAndSettle();
    expect(sp.getString('tracker-prefs'), contains('"theme":"dark"'));
  });

  testWidgets('zikr rejimi: ruxsat yo‘q bo‘lsa tushuntirish oynasi chiqadi', (tester) async {
    final log = <MethodCall>[];
    await pump(tester, log: log);
    await tester.tap(find.text('Zikr rejimi (ovoz tugmasi x3)'));
    await tester.pumpAndSettle();
    expect(log.where((c) => c.method == 'zkSet'), hasLength(1));
    expect(find.text(UiStr.sSozlamalarniOchish), findsOneWidget);
    await tester.tap(find.text(UiStr.sKeyinroq));
    await tester.pumpAndSettle();
    expect(log.where((c) => c.method == 'openA11y'), isEmpty);
  });
}
