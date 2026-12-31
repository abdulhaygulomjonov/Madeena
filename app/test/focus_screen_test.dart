import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_screen.dart';
import 'package:madeena_app/features/focus/focus_store.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Orol animatsiyasi to'xtamaydi, shuning uchun pumpAndSettle ishlatilmaydi.
  Future<FocusStore> pump(WidgetTester tester, {Map<String, dynamic>? nd}) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    mockNative();
    final (sp, prefs) = await mockPrefs({
      'tracker-prefs': '{"vibe":false,"sound":false}',
      if (nd != null) 'nd-v1': jsonEncode(nd),
    });
    await tester.pumpWidget(harness(sp: sp, store: memStore(prefs), child: const FocusScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    return ProviderScope.containerOf(tester.element(find.byType(FocusScreen))).read(focusProvider);
  }

  Future<void> unmount(WidgetTester tester) => tester.pumpWidget(const SizedBox.shrink());

  testWidgets('bosh qism: tugma va bo‘limlar ko‘rinadi', (tester) async {
    await pump(tester);
    expect(find.text('Boshlash'), findsOneWidget);
    expect(find.text('Daraxtlar'), findsOneWidget);
    expect(find.text('Orollar'), findsOneWidget);
    expect(find.text('0 daqiqa · 0.0 soat fokus'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('bugungi seans daqiqalari kartada chiqadi', (tester) async {
    await pump(tester, nd: {
      'ses': [
        {'t': DateTime.now().millisecondsSinceEpoch, 'm': 90, 's': 0},
      ],
    });
    expect(find.text('90 daqiqa · 1.5 soat fokus'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('"Daraxtlar" bo‘limi ochiladi va orqaga qaytadi', (tester) async {
    final f = await pump(tester);
    await tester.tap(find.text('Daraxtlar'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(f.section, 't');
    await tester.tap(find.text('←'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(f.section, isNull);
    await unmount(tester);
  });

  testWidgets('"Boshlash" seansni darhol emas, sozlash oynasini ochadi', (tester) async {
    final f = await pump(tester);
    await tester.tap(find.text('Boshlash'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(f.section, 's');
    expect(f.run, isNull);
    await unmount(tester);
  });
}
