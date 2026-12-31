import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/mini_apps/zikr_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SharedPreferences> pump(
    WidgetTester tester, {
    Map<String, Object> init = const {},
    Map<String, Object?> native = const {},
  }) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    mockNative(native);
    final (sp, prefs) = await mockPrefs({'tracker-prefs': '{"vibe":false}', ...init});
    await tester.pumpWidget(harness(sp: sp, store: memStore(prefs), child: const ZikrScreen()));
    await tester.pumpAndSettle();
    return sp;
  }

  testWidgets('bosilganda sanoq, bugungi va jami hisob oshadi va saqlanadi', (tester) async {
    final sp = await pump(tester);
    await tester.tap(find.text('0'));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Bugun: 1'), findsOneWidget);
    expect(find.text('${UiStr.sJami}: 1'), findsOneWidget);
    expect(sp.getString('zk-count'), '1');
    expect(sp.getString('zk-total'), '1');
  });

  testWidgets('maqsaddan oshganda sanoq noldan boshlanadi', (tester) async {
    final sp = await pump(tester, init: {'zk-count': '33', 'zk-target': '33'});
    await tester.tap(find.text('33').first);
    await tester.pump();
    expect(sp.getString('zk-count'), '0');
  });

  testWidgets('"Nolga tushirish" faqat joriy sanoqni tozalaydi', (tester) async {
    final sp = await pump(tester, init: {'zk-count': '5', 'zk-total': '40'});
    await tester.tap(find.text(UiStr.sNolgaTushirish));
    await tester.pump();
    expect(sp.getString('zk-count'), '0');
    expect(sp.getString('zk-total'), '40');
  });

  testWidgets('yangi zikr qo‘shiladi va tanlanadi', (tester) async {
    final sp = await pump(tester);
    await tester.ensureVisible(find.text('Qo’shish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Qo’shish'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Salovat');
    await tester.tap(find.text('Saqlash'));
    await tester.pumpAndSettle();
    expect(sp.getString('zk-sel'), 'Salovat');
    expect(sp.getString('zk-list'), contains('Salovat'));
  });

  testWidgets('native sanagan zikrlar qo‘shiladi', (tester) async {
    final sp = await pump(tester, native: {'zkTake': 4});
    expect(sp.getString('zk-total'), '4');
  });
}
