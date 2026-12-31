import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/timeblock/time_block_logic.dart';
import 'package:madeena_app/features/timeblock/time_block_view.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Faqat o'qish va ko'rinish: saqlash (disk) chaqiradigan amallar bu yerda yo'q.
  Future<void> pump(WidgetTester tester, {bool done = false}) async {
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    mockNative();
    final (sp, prefs) = await mockPrefs();
    final store = memStore(prefs, data: {
      'acts': [
        {'id': 1, 'n': 'Dars', 'i': 'book', 'c': '#336699'},
      ],
      'blocks': [
        {'id': 10, 'a': 1, 'd': todayKey(), 's': '09:00', 'e': '10:30', 'rep': 'none', 'title': 'Matematika'},
      ],
      'bdone': {if (done) '10|${todayKey()}': 1},
    });
    await tester.pumpWidget(harness(sp: sp, store: store, child: const TimeBlockView()));
    await tester.pumpAndSettle();
  }

  testWidgets('bugungi blok vaqti va davomiyligi bilan chiqadi', (tester) async {
    await pump(tester);
    expect(find.text('Matematika'), findsOneWidget);
    expect(find.textContaining('1 soat 30 daq · 09:00–10:30'), findsOneWidget);
    expect(find.text('Bajarilgan: 0 / 1 blok'), findsOneWidget);
  });

  testWidgets('bajarilgan blok hisobda ko‘rinadi', (tester) async {
    await pump(tester, done: true);
    expect(find.text('Bajarilgan: 1 / 1 blok'), findsOneWidget);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('keyingi kunda bir martalik blok yo‘q', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(UiStr.a11yKeyingi));
    await tester.pumpAndSettle();
    expect(find.text('Matematika'), findsNothing);
  });

  testWidgets('"Faoliyatlar" bo‘limi blok sonini ko‘rsatadi', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Faoliyatlar'));
    await tester.pumpAndSettle();
    expect(find.text('1 ta blok'), findsOneWidget);
    // Tanlov statik: keyingi testlar uchun qaytaramiz.
    await tester.tap(find.text('Kun jadvali'));
    await tester.pumpAndSettle();
  });
}
