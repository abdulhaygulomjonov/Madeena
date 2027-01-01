import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/features/focus/focus_shop.dart';
import 'package:madeena_app/features/focus/focus_store.dart';
import 'package:madeena_app/features/focus/focus_widgets.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// 300 daqiqalik bitta seans: 300 yulduz.
  Future<FocusStore> open(WidgetTester tester, FocusPage page) async {
    usePhoneView(tester);
    mockNative();
    final (sp, prefs) = await mockPrefs({
      'tracker-prefs': '{"vibe":false,"sound":false}',
      'nd-v1': jsonEncode({
        'ses': [
          {'t': DateTime.now().millisecondsSinceEpoch, 'm': 300, 's': 0},
        ],
      }),
    });
    await tester.pumpWidget(harness(sp: sp, store: memStore(prefs), child: FocusPageView(page: page)));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(FocusPageView))).read(focusProvider);
  }

  testWidgets('do\'kon: kiyim sotib olinadi va kiyiladi', (tester) async {
    final f = await open(tester, FocusPage.shop);
    // Balans AppBar'da tekshiriladi: narxi 300 bo'lgan kiyim ham '★ 300' chiqaradi.
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('★ 300')), findsOneWidget);
    await tester.tap(find.text('Qalb · Bitiruvchi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sotib olish'));
    await tester.pumpAndSettle();
    expect(f.owns('c:h2'), isTrue);
    expect(f.balance, 50);
    await tester.tap(find.text('Kiyish'));
    await tester.pumpAndSettle();
    expect(f.character, 'h2');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('do\'kon: orollar bo\'limiga o\'tadi', (tester) async {
    await open(tester, FocusPage.shop);
    await tester.tap(find.text('Orollar'));
    await tester.pumpAndSettle();
    expect(find.text('12 ta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('nishonlar soni seanslarga qarab chiqadi', (tester) async {
    await open(tester, FocusPage.badges);
    expect(find.text('3 / 9'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('FocusButton: onTap bo\'lmasa bosilmaydi, FocusChip bosiladi', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const FocusButton('yopiq', onTap: null),
          FocusChip('chip', onTap: () => taps++),
        ]),
      ),
    ));
    await tester.tap(find.text('yopiq'));
    await tester.tap(find.text('chip'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });
}
