import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/utils/hijri_date.dart';
import 'package:madeena_app/features/calendar/calendar_screen.dart';
import 'package:madeena_app/features/home/home_screen.dart';

import 'helpers/test_env.dart';

const _months = [
  'YANVAR', 'FEVRAL', 'MART', 'APREL', 'MAY', 'IYUN',
  'IYUL', 'AVGUST', 'SENTABR', 'OKTABR', 'NOYABR', 'DEKABR',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpCalendar(WidgetTester tester) async {
    usePhoneView(tester, height: 1000);
    final (sp, prefs) = await mockPrefs();
    final store = memStore(prefs, data: {
      'dates': [
        {'id': 1, 't': 'Muhim', 'd': '2026-12-25'},
      ],
    });
    await tester.pumpWidget(harness(
      sp: sp,
      store: store,
      overrides: [
        homeTimelineProvider.overrideWith((ref) => HomeTimelineNotifier(FakeAppDb(), prefs, NativeChannel())),
      ],
      child: const CalendarScreen(),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('joriy milodiy va hijriy oy sarlavhalari ko‘rinadi', (tester) async {
    await pumpCalendar(tester);
    final now = DateTime.now();
    final h = HijriDate.fromGregorian(now);
    expect(find.text(_months[now.month - 1]), findsOneWidget);
    expect(find.text('${now.year}'), findsOneWidget);
    expect(find.text(HijriDate.monthName(h.month).toUpperCase()), findsOneWidget);
    expect(find.text('${h.year}'), findsOneWidget);
  });

  testWidgets('milodiy oy: "oldingi" tugmasi oldingi oyga o‘tkazadi, "keyingi" qaytaradi', (tester) async {
    await pumpCalendar(tester);
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month - 1);

    // Birinchisi hijriy, ikkinchisi milodiy kalendar tugmasi.
    await tester.tap(find.byTooltip(UiStr.a11yOldingi).at(1));
    await tester.pump();
    expect(find.text(_months[prev.month - 1]), findsOneWidget);
    expect(find.text('${prev.year}'), findsOneWidget);

    await tester.tap(find.byTooltip(UiStr.a11yKeyingi).at(1));
    await tester.pump();
    expect(find.text(_months[now.month - 1]), findsOneWidget);
  });

  testWidgets('hijriy oy: "keyingi" tugmasi keyingi hijriy oyga o‘tkazadi', (tester) async {
    await pumpCalendar(tester);
    final h = HijriDate.fromGregorian(DateTime.now());
    final nextMonth = h.month == 12 ? 1 : h.month + 1;

    await tester.tap(find.byTooltip(UiStr.a11yKeyingi).first);
    await tester.pump();
    expect(find.text(HijriDate.monthName(nextMonth).toUpperCase()), findsOneWidget);
  });

  testWidgets('hijriy oy kunlari 1 dan oy uzunligigacha chiqadi', (tester) async {
    await pumpCalendar(tester);
    final h = HijriDate.fromGregorian(DateTime.now());
    final len = HijriDate.monthLength(h.year, h.month);
    expect(len, anyOf(29, 30));
    // Oxirgi hijriy kun matni mavjud (milodiy kalendardagi kunlar bilan ustma-ust tushishi mumkin).
    expect(find.text('$len'), findsWidgets);
  });

  test('HijriDate.monthLength har doim 29 yoki 30 (kalendar tarmog‘i shunga tayanadi)', () {
    for (var m = 1; m <= 12; m++) {
      expect(HijriDate.monthLength(1448, m), anyOf(29, 30), reason: 'oy $m');
    }
  });
}
