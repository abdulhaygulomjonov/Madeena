import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/tables/original_tables_screen.dart';

import 'helpers/test_env.dart';

Map<String, dynamic> _t(int id, String name, {List<int> tags = const [], List<Map<String, dynamic>>? cols, int m = 0}) => {
      'id': id,
      'n': name,
      'tags': tags,
      'cols': cols ?? [{'id': 1, 'n': 'A', 't': 'text', 'w': 1}],
      'rows': [{'id': 1, 'v': <String, dynamic>{}}],
      'm': m,
    };

const _emptyHint = 'Jadval yo’q. “+ Jadval” tugmasi bilan yarating.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late UnifiedStore store;
  late ProviderContainer container;

  List tables() => (store.data['tb'] as Map)['tables'] as List;

  Future<void> pumpTables(
    WidgetTester tester, {
    List<Map<String, dynamic>>? tbls,
    List<Map<String, dynamic>> tags = const [],
    Map<String, Object> prefsInit = const {},
  }) async {
    usePhoneView(tester, height: 1600);
    mockPathProvider();
    final (sp, prefs) = await mockPrefs(prefsInit);
    store = memStore(prefs, data: {
      'tb': {
        'tags': tags,
        'tables': tbls ??
            [
              _t(1, '10 Oylik', tags: [1], m: 5),
              _t(2, '2 Kunlik', m: 9),
              _t(3, 'Budjet', m: 1, cols: [
                {'id': 5, 'n': 'Narx', 't': 'amount', 'w': 1},
              ]),
            ],
      },
    });
    await tester.pumpWidget(harness(sp: sp, store: store, child: const OriginalTablesScreen()));
    container = ProviderScope.containerOf(tester.element(find.byType(OriginalTablesScreen)));
    await tester.pumpAndSettle();
  }

  const tagList = [
    {'id': 1, 'n': 'Ish', 'c': '#ee5f93'},
  ];

  Finder rowMenu(int i) => find.byTooltip(UiStr.a11yQoshimcha).at(i);
  double top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  Future<void> choose(WidgetTester tester, String text) async {
    await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text(text)));
    await tester.pumpAndSettle();
  }

  testWidgets('jadval yo‘q: bo‘sh holat matni va "+ Jadval" tugmasi', (tester) async {
    await pumpTables(tester, tbls: []);
    expect(find.text(_emptyHint), findsOneWidget);
    expect(find.text(UiStr.sJadval), findsOneWidget);
  });

  testWidgets('shrift 1.3x: ro‘yxat va menyular overflowsiz chiziladi', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpTables(tester, tags: tagList);
    expect(tester.takeException(), isNull);
    await tester.tap(rowMenu(0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ro‘yxat: nom, qator/ustun soni va umumiy son', (tester) async {
    await pumpTables(tester, tags: tagList);
    expect(find.text('10 Oylik'), findsOneWidget);
    expect(find.text('2 Kunlik'), findsOneWidget);
    expect(find.text('Budjet'), findsOneWidget);
    expect(find.text('1 qator · 1 ustun'), findsNWidgets(3));
    expect(find.text('Hamma jadvallar (3) ▾'), findsOneWidget);
    expect(find.text('Ish'), findsOneWidget, reason: 'teg belgisi jadval kartasida');
  });

  testWidgets('nom boshidagi raqam bo‘yicha guruhlanadi va tabiiy tartibda: 2 < 10 < harf', (tester) async {
    await pumpTables(tester);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('Boshqa'), findsOneWidget);
    expect(top(tester, '2 Kunlik'), lessThan(top(tester, '10 Oylik')));
    expect(top(tester, '10 Oylik'), lessThan(top(tester, 'Budjet')));
  });

  testWidgets('qidiruv: nom bo‘yicha filtrlaydi, topilmasa xabar chiqadi', (tester) async {
    await pumpTables(tester);
    await tester.enterText(find.byType(TextField), 'bud');
    await tester.pumpAndSettle();
    expect(find.text('Budjet'), findsOneWidget);
    expect(find.text('2 Kunlik'), findsNothing);
    expect(find.text('Hamma jadvallar (1) ▾'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Hech narsa topilmadi'), findsOneWidget);
  });

  testWidgets('saqlangan kamayish tartibi qayta tiklanadi', (tester) async {
    await pumpTables(tester, prefsInit: {'tb-sort': 'name', 'tb-asc': '0'});
    expect(top(tester, 'Budjet'), lessThan(top(tester, '10 Oylik')));
    expect(top(tester, '10 Oylik'), lessThan(top(tester, '2 Kunlik')));
  });

  testWidgets('saralash menyusi: tartibni almashtiradi va saqlaydi', (tester) async {
    await pumpTables(tester);
    await tester.tap(find.byTooltip(UiStr.sSaralash));
    await tester.pumpAndSettle();
    await choose(tester, 'Tartib: o\'sish ▲ (almashtirish)');
    expect(top(tester, 'Budjet'), lessThan(top(tester, '2 Kunlik')));
    expect(store.getLs('tb-asc'), '0');
  });

  testWidgets('teg bo‘yicha filtr', (tester) async {
    await pumpTables(tester, tags: tagList);
    await tester.tap(find.text('Hamma jadvallar (3) ▾'));
    await tester.pumpAndSettle();
    await choose(tester, 'Ish');
    expect(find.text('Ish (1) ▾'), findsOneWidget);
    expect(find.text('10 Oylik'), findsOneWidget);
    expect(find.text('2 Kunlik'), findsNothing);
    expect(find.text('Budjet'), findsNothing);
  });

  testWidgets('o‘chirish: tasdiqlanganda jadval ro‘yxatdan va ma‘lumotdan ketadi', (tester) async {
    await pumpTables(tester);
    await tester.tap(rowMenu(0)); // 2 Kunlik
    await tester.pumpAndSettle();
    await choose(tester, 'O\'chirish');
    expect(find.text('"2 Kunlik" jadvali o\'chirilsinmi?'), findsOneWidget);
    await tester.tap(find.text(UiStr.sOchirish2));
    await tester.pumpAndSettle();

    expect(find.text('2 Kunlik'), findsNothing);
    expect(tables().map((e) => e['n']), ['10 Oylik', 'Budjet']);
  });

  testWidgets('o‘chirish: bekor qilinsa hech narsa o‘zgarmaydi', (tester) async {
    await pumpTables(tester);
    await tester.tap(rowMenu(0));
    await tester.pumpAndSettle();
    await choose(tester, 'O\'chirish');
    await tester.tap(find.text(UiStr.sBekor));
    await tester.pumpAndSettle();
    expect(find.text('2 Kunlik'), findsOneWidget);
    expect(tables(), hasLength(3));
  });

  testWidgets('nomini o‘zgartirish: bo‘sh nom e‘tiborga olinmaydi', (tester) async {
    await pumpTables(tester);
    await tester.tap(rowMenu(0));
    await tester.pumpAndSettle();
    await choose(tester, 'Nomini o\'zgartirish');
    await tester.enterText(find.byType(TextFormField), '  Kun rejasi  ');
    await tester.tap(find.text(UiStr.sSaqlash));
    await tester.pumpAndSettle();
    expect(find.text('Kun rejasi'), findsOneWidget);
    expect(find.text('2 Kunlik'), findsNothing);

    // Tartib: 10 Oylik, Budjet, Kun rejasi -> o'zgartirilgan jadval uchinchi.
    await tester.tap(rowMenu(2));
    await tester.pumpAndSettle();
    await choose(tester, 'Nomini o\'zgartirish');
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.text(UiStr.sSaqlash));
    await tester.pumpAndSettle();
    expect(tables().where((e) => e['id'] == 2).single['n'], 'Kun rejasi');
  });

  testWidgets('teglar: jadvalga teg biriktiriladi', (tester) async {
    await pumpTables(tester, tags: tagList);
    await tester.tap(rowMenu(0)); // 2 Kunlik: tegsiz
    await tester.pumpAndSettle();
    await choose(tester, 'Teglar');
    await tester.tap(find.byType(FilterChip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UiStr.sSaqlash));
    await tester.pumpAndSettle();
    expect(tables().where((e) => e['id'] == 2).single['tags'], [1]);
  });

  testWidgets('teglar: teg yo‘q bo‘lsa tushuntirish ko‘rsatiladi', (tester) async {
    await pumpTables(tester);
    await tester.tap(rowMenu(0));
    await tester.pumpAndSettle();
    await choose(tester, 'Teglar');
    expect(find.text(UiStr.sTegYoqAvvalYarating), findsOneWidget);
  });

  group('statistikaga qo‘shish', () {
    testWidgets('mos ustun yo‘q bo‘lsa xabar chiqadi va hech narsa qo‘shilmaydi', (tester) async {
      await pumpTables(tester, tbls: [_t(1, 'Bo‘sh', cols: [])]);
      await tester.tap(rowMenu(0));
      await tester.pumpAndSettle();
      await choose(tester, 'Statistikaga qo\'shish (vizualizatsiya)');
      expect(find.textContaining('vizualizatsiya uchun belgi'), findsOneWidget);
      expect((store.data['stw'] as List), isEmpty);
    });

    testWidgets('summa ustuni: bir marta qo‘shiladi, takrorda "allaqachon bor" deyiladi', (tester) async {
      await pumpTables(tester);
      Future<void> addSum() async {
        await tester.tap(rowMenu(2)); // Budjet
        await tester.pumpAndSettle();
        await choose(tester, 'Statistikaga qo\'shish (vizualizatsiya)');
        await choose(tester, 'Summa grafigi: Narx');
      }

      await addSum();
      expect(find.text('Statistikaga qo\'shildi'), findsOneWidget);
      var stw = store.data['stw'] as List;
      expect(stw, hasLength(1));
      expect(stw.single['tid'], 3);
      expect(stw.single['k'], 'sum');
      expect(stw.single['c'], 5);
      expect(stw.single['p'], 'month');

      await tester.tap(find.text(UiStr.sYopish));
      await tester.pumpAndSettle();
      await addSum();
      expect(find.text('Bu allaqachon Statistikada bor'), findsOneWidget);
      expect((store.data['stw'] as List), hasLength(1));
    });

    testWidgets('"Statistikani ochish" Statistika tabiga o‘tkazadi', (tester) async {
      await pumpTables(tester);
      await tester.tap(rowMenu(2));
      await tester.pumpAndSettle();
      await choose(tester, 'Statistikaga qo\'shish (vizualizatsiya)');
      await choose(tester, 'Summa grafigi: Narx');
      await tester.tap(find.text(UiStr.sStatistikaniOchish));
      await tester.pumpAndSettle();
      expect(container.read(navProvider).tab, MainTab.stats);
    });
  });
}
