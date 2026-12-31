import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/features/notifications/memo_store.dart';
import 'package:madeena_app/features/notifications/notif_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(SharedPreferences, List<MethodCall>)> pump(
    WidgetTester tester, {
    Map<String, Object> init = const {},
    Map<String, Object?> native = const {},
  }) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final log = <MethodCall>[];
    mockNative(native, log);
    final (sp, prefs) = await mockPrefs(init);
    await tester.pumpWidget(harness(sp: sp, store: memStore(prefs), child: const NotifSettingsScreen()));
    await tester.pumpAndSettle();
    return (sp, log);
  }

  testWidgets('saqlangan maxsus bildirishnoma ko‘rinadi', (tester) async {
    await pump(tester, init: {
      MemoStore.key: jsonEncode([
        {'id': 1, 'text': 'Suv iching', 'times': ['09:00', '12:00'], 'on': 1},
      ]),
    });
    expect(find.text('Suv iching'), findsOneWidget);
    expect(find.text('2 ta vaqt: 09:00, 12:00'), findsOneWidget);
  });

  testWidgets('namoz bildirishnomasini o‘chirish saqlanadi', (tester) async {
    final (sp, log) = await pump(tester);
    await tester.tap(find.text(UiStr.sNamozVaqtiBildirishnomasi));
    await tester.pumpAndSettle();
    expect(sp.getBool('prayer-notif-on'), isFalse);
    expect(log.any((c) => c.method == 'notifSync'), isTrue);
  });

  testWidgets('fon xizmati holati native’dan o‘qiladi va o‘zgaradi', (tester) async {
    final (_, log) = await pump(tester, native: {'getKeep': true});
    await tester.tap(find.text(UiStr.sFondaIshlashXizmati));
    await tester.pumpAndSettle();
    final call = log.lastWhere((c) => c.method == 'setKeep');
    expect((call.arguments as Map)['on'], isFalse);
  });

  testWidgets('batareya qatori tizim ruxsatini so‘raydi', (tester) async {
    final (_, log) = await pump(tester);
    await tester.tap(find.text('Eslatmalar kechiksa: batareya'));
    await tester.pumpAndSettle();
    final call = log.lastWhere((c) => c.method == 'perm');
    expect((call.arguments as Map)['which'], 'battery');
  });
}
