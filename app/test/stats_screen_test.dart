import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/stats/stats_screen.dart';
import 'package:madeena_app/features/tables/original_grid_screen.dart';
import 'package:madeena_app/features/timeblock/time_block_logic.dart';
import 'package:madeena_app/features/timeblock/time_block_widgets.dart';

import 'helpers/test_env.dart';

Map<String, dynamic> _table() => {
      'id': 1,
      'n': 'Odatlar',
      'cols': [
        {'id': 10, 'n': 'Namoz', 't': 'check'},
        {'id': 11, 'n': 'Summa', 't': 'amount'},
        {'id': 12, 'n': 'Toifa', 't': 'text'},
      ],
      'rows': [
        {'id': 1, 'v': {'10': true, '11': 1500, '12': 'A'}},
        {'id': 2, 'v': {'10': false, '11': 2500, '12': 'A'}},
        {'id': 3, 'v': {'12': 'B'}},
      ],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<UnifiedStore> pumpStats(WidgetTester tester, {List<Map<String, dynamic>> stw = const []}) async {
    usePhoneView(tester, height: 2400);
    final (sp, prefs) = await mockPrefs();
    final store = memStore(prefs, data: {
      'tb': {
        'tags': [],
        'tables': [_table()],
      },
      'stw': stw,
    });
    await tester.pumpWidget(harness(sp: sp, store: store, child: const StatsScreen()));
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> openFromCard(WidgetTester tester) async {
    await tester.tap(find.byTooltip(UiStr.a11yQoshimcha));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jadvalni ochish'));
    await tester.pumpAndSettle();
  }

  testWidgets('statistikadan ochilgan jadval tahrirlash deb belgilanadi', (tester) async {
    mockPathProvider();
    final store = await pumpStats(tester, stw: [
      {'tid': 1, 'k': 'check'},
    ]);
    await openFromCard(tester);
    expect(store.editing, 1);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(store.editing, 0);
  });

  testWidgets('sinxrondan keyin jadval yangi nusxadan ochiladi', (tester) async {
    mockPathProvider();
    final store = await pumpStats(tester, stw: [
      {'tid': 1, 'k': 'check'},
    ]);
    final next = jsonDecode(jsonEncode(store.env)) as Map<String, dynamic>;
    next['data']['tb']['tables'][0]['n'] = 'Yangi nom';
    // saveWork haqiqiy fayl yozadi, shuning uchun runAsync kerak.
    await tester.runAsync(() => store.replaceEnvelope(next));
    await tester.pumpAndSettle();

    await openFromCard(tester);
    final grid = tester.widget<OriginalGridScreen>(find.byType(OriginalGridScreen));
    expect(grid.table['n'], 'Yangi nom');
    expect(identical(grid.env, store.env), isTrue);
  });

  testWidgets('yuqoridagi ikki tab: Sectograph va Time block', (tester) async {
    await pumpStats(tester);
    expect(find.text('Sectograph'), findsOneWidget);
    expect(find.text('Time block'), findsOneWidget);
  });

  testWidgets('statistika kartalari yo‘q bo‘lsa faqat kunlik diagramma chiqadi', (tester) async {
    await pumpStats(tester);
    expect(find.byTooltip(UiStr.a11yQoshimcha), findsNothing);
  });

  testWidgets('belgilash ustuni: foiz, bajarilgan va bajarilmagan soni', (tester) async {
    await pumpStats(tester, stw: [
      {'tid': 1, 'k': 'check'},
    ]);
    expect(find.text('Odatlar'), findsOneWidget);
    // 3 qator × 1 belgi ustuni: 1 ta bajarilgan, bo‘sh katak bajarilmagan hisoblanadi.
    expect(find.text('33%'), findsOneWidget);
    expect(find.text('Bajarilgan: 1'), findsOneWidget);
    expect(find.text('Bajarilmagan: 2 · Jami: 3'), findsOneWidget);
  });

  testWidgets('summa kartasi: jami va o‘rtacha', (tester) async {
    await pumpStats(tester, stw: [
      {'tid': 1, 'k': 'sum', 'c': 11},
    ]);
    expect(find.text('Odatlar · Summa'), findsOneWidget);
    expect(find.text('4000'), findsOneWidget);
    expect(find.text('Yozuvlar: 2 · O’rtacha: 2000'), findsOneWidget);
  });

  testWidgets('matn ustuni kartasi: qiymatlar chastotasi', (tester) async {
    await pumpStats(tester, stw: [
      {'tid': 1, 'k': 'top', 'c': 12},
    ]);
    expect(find.text('Odatlar · Toifa'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
  });

  testWidgets('yo‘q jadvalga havola qilgan karta o‘tkazib yuboriladi', (tester) async {
    await pumpStats(tester, stw: [
      {'tid': 999, 'k': 'check'},
    ]);
    expect(find.byTooltip(UiStr.a11yQoshimcha), findsNothing);
  });

  testWidgets('bir nechta karta tartib bilan chiqadi', (tester) async {
    await pumpStats(tester, stw: [
      {'tid': 1, 'k': 'check'},
      {'tid': 1, 'k': 'sum', 'c': 11},
    ]);
    expect(find.byTooltip(UiStr.a11yQoshimcha), findsNWidgets(2));
    final a = tester.getTopLeft(find.text('Odatlar')).dy;
    final b = tester.getTopLeft(find.text('Odatlar · Summa')).dy;
    expect(a, lessThan(b));
  });

  test('tbDayProvider: boshlang‘ich qiymat bugun, kunni surish oy chegarasidan o‘tadi', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(tbDayProvider), todayKey());

    // StatsScreen "oldingi/keyingi" tugmalari aynan shu formula bilan kunni suradi.
    String shift(String k, int n) {
      final d = pk(k);
      return keyOf(DateTime(d.year, d.month, d.day + n));
    }

    c.read(tbDayProvider.notifier).state = '2026-12-31';
    c.read(tbDayProvider.notifier).state = shift(c.read(tbDayProvider), 1);
    expect(c.read(tbDayProvider), '2027-01-01');
    c.read(tbDayProvider.notifier).state = shift(c.read(tbDayProvider), -2);
    expect(c.read(tbDayProvider), '2026-12-30');
    c.read(tbDayProvider.notifier).state = shift('2024-02-28', 1);
    expect(c.read(tbDayProvider), '2024-02-29');
  });
}
