import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/onboarding/onboarding_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_env.dart';

const _doneKey = 'g-onb-done';
const _p1 = 'Kun jadvali va Namoz vaqtlari';
const _p2 = 'Daloil, Zikrlar va Jadvallar';
const _p3 = 'Fokus bog‘i va Xavfsiz zaxira';
const _skip = 'O‘tkazib yuborish';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(SharedPreferences, PrefsStore)> pumpOverlay(
    WidgetTester tester, {
    Map<String, Object> prefsInit = const {},
    Map<String, dynamic>? data,
  }) async {
    usePhoneView(tester, height: 900);
    final (sp, prefs) = await mockPrefs(prefsInit);
    final store = memStore(prefs, data: data);
    await tester.pumpWidget(harness(
      sp: sp,
      store: store,
      // Overlay Positioned.fill ishlatadi, shuning uchun Stack ichida turishi kerak.
      child: const Stack(children: [Center(child: Text('asosiy ekran')), OnboardingOverlay()]),
    ));
    await tester.pumpAndSettle();
    return (sp, prefs);
  }

  testWidgets('yangi foydalanuvchiga birinchi sahifa ko‘rinadi', (tester) async {
    await pumpOverlay(tester);
    expect(find.text(_p1), findsOneWidget);
    expect(find.text('Keyingi'), findsOneWidget);
    expect(find.text(_skip), findsOneWidget);
  });

  testWidgets('"Keyingi" sahifalarni ketma-ket almashtiradi, oxirida ikki tanlov', (tester) async {
    await pumpOverlay(tester);
    await tester.tap(find.text('Keyingi'));
    await tester.pumpAndSettle();
    expect(find.text(_p2), findsOneWidget);
    expect(find.text(_p1), findsNothing);

    await tester.tap(find.text('Keyingi'));
    await tester.pumpAndSettle();
    expect(find.text(_p3), findsOneWidget);
    expect(find.text('Google bilan kirish'), findsOneWidget);
    expect(find.text('Mehmon sifatida davom etish'), findsOneWidget);
    expect(find.text('Keyingi'), findsNothing);
  });

  testWidgets('"Mehmon sifatida davom etish" tanishtiruvni yopadi va tugaganini eslab qoladi', (tester) async {
    final (_, prefs) = await pumpOverlay(tester);
    await tester.tap(find.text('Keyingi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keyingi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehmon sifatida davom etish'));
    await tester.pumpAndSettle();

    expect(find.text(_p3), findsNothing);
    expect(find.text('asosiy ekran'), findsOneWidget);
    expect(prefs.getString(_doneKey), '1');
  });

  testWidgets('"O‘tkazib yuborish" darhol yopadi va eslab qoladi', (tester) async {
    final (_, prefs) = await pumpOverlay(tester);
    await tester.tap(find.text(_skip));
    await tester.pumpAndSettle();

    expect(find.text(_p1), findsNothing);
    expect(prefs.getString(_doneKey), '1');
  });

  testWidgets('allaqachon ko‘rilgan bo‘lsa ko‘rsatilmaydi', (tester) async {
    await pumpOverlay(tester, prefsInit: {_doneKey: '1'});
    expect(find.text(_p1), findsNothing);
    expect(find.text('asosiy ekran'), findsOneWidget);
  });

  testWidgets('ma’lumoti bor foydalanuvchiga (vazifa) ko‘rsatilmaydi va ko‘rildi deb belgilanadi', (tester) async {
    final (_, prefs) = await pumpOverlay(tester, data: {
      'tasks': [
        {'t': 'Eski vazifa'},
      ],
    });
    expect(find.text(_p1), findsNothing);
    expect(prefs.getString(_doneKey), '1');
  });

  testWidgets('jadvali bor foydalanuvchiga ko‘rsatilmaydi', (tester) async {
    await pumpOverlay(tester, data: {
      'tb': {
        'tags': [],
        'tables': [
          {'id': 1, 'n': 'T', 'cols': [], 'rows': []},
        ],
      },
    });
    expect(find.text(_p1), findsNothing);
  });

  testWidgets('PIN o‘rnatgan (tracker-auth) foydalanuvchiga ko‘rsatilmaydi', (tester) async {
    await pumpOverlay(tester, prefsInit: {'tracker-auth': 'xesh'});
    expect(find.text(_p1), findsNothing);
  });

  testWidgets('sanasi bor foydalanuvchiga ko‘rsatilmaydi', (tester) async {
    await pumpOverlay(tester, data: {
      'dates': [
        {'id': 1, 't': 'Sana', 'd': '2027-01-01'},
      ],
    });
    expect(find.text(_p1), findsNothing);
  });
}
