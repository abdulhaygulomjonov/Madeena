import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/dates/dates_screen.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpDates(WidgetTester tester, {List<Map<String, dynamic>>? dates}) async {
    usePhoneView(tester);
    final (sp, prefs) = await mockPrefs();
    final store = memStore(prefs, data: {if (dates != null) 'dates': dates});
    await tester.pumpWidget(harness(sp: sp, store: store, child: const DatesScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('forma ko‘rinadi, ro‘yxat bo‘sh', (tester) async {
    await pumpDates(tester);
    expect(find.text(UiStr.sSanaQoshish), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('sanalar o‘sish tartibida ko‘rsatiladi', (tester) async {
    await pumpDates(tester, dates: [
      {'id': 1, 't': 'Navro‘z', 'd': '2027-03-21'},
      {'id': 2, 't': 'Ramazon', 'd': '2027-02-08'},
      {'id': 3, 't': 'Qurbon hayit', 'd': '2027-05-16'},
    ]);

    final ramazon = tester.getTopLeft(find.text('Ramazon')).dy;
    final navroz = tester.getTopLeft(find.text('Navro‘z')).dy;
    final qurbon = tester.getTopLeft(find.text('Qurbon hayit')).dy;
    expect(ramazon, lessThan(navroz));
    expect(navroz, lessThan(qurbon));
  });

  testWidgets('eslatmasiz sana faqat sanani ko‘rsatadi', (tester) async {
    await pumpDates(tester, dates: [
      {'id': 1, 't': 'Navro‘z', 'd': '2027-03-21'},
    ]);
    expect(find.text('2027-03-21'), findsOneWidget);
  });

  testWidgets('eslatma: "N kun oldin" va vaqt ko‘rsatiladi', (tester) async {
    await pumpDates(tester, dates: [
      {'id': 1, 't': 'Ramazon', 'd': '2027-02-08', 'rd': 3, 'rt': '08:30'},
    ]);
    expect(find.text('2027-02-08 · 3 kun oldin, 08:30'), findsOneWidget);
  });

  testWidgets('eslatma "shu kuni" va vaqt yo‘q bo‘lsa 09:00', (tester) async {
    await pumpDates(tester, dates: [
      {'id': 1, 't': 'Tug‘ilgan kun', 'd': '2027-04-01', 'rd': 0},
    ]);
    expect(find.text('2027-04-01 · shu kuni, 09:00'), findsOneWidget);
  });

  testWidgets('buzilgan yozuvlar o‘tkazib yuboriladi', (tester) async {
    usePhoneView(tester);
    final (sp, prefs) = await mockPrefs();
    final store = memStore(prefs, data: {
      'dates': ['matn', 5, null, {'id': 1, 't': 'Yaroqli', 'd': '2027-01-01'}],
    });
    await tester.pumpWidget(harness(sp: sp, store: store, child: const DatesScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    expect(find.text('Yaroqli'), findsOneWidget);
  });

  testWidgets('bo‘sh nom bilan "Sana qo‘shish" hech narsa qo‘shmaydi', (tester) async {
    await pumpDates(tester);
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.text(UiStr.sSanaQoshish));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('eslatma tanlovi: 5 ta variant', (tester) async {
    await pumpDates(tester);
    await tester.tap(find.byType(DropdownButton<int?>));
    await tester.pumpAndSettle();
    for (final s in [UiStr.sKerakEmas, UiStr.sShuKuni, UiStr.s1KunOldin, UiStr.s3KunOldin, UiStr.s1HaftaOldin]) {
      expect(find.text(s), findsWidgets);
    }
  });
}
