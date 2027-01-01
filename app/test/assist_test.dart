import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/features/assistive/assist_host.dart';
import 'package:madeena_app/features/assistive/assist_panel.dart';
import 'package:madeena_app/features/assistive/assist_store.dart';

import 'helpers/test_env.dart';

const _native = {
  'astGet': '{"init":1,"on":true,"side":1,"y":0.5,"fav":[]}',
  'astNative': false,
  'appList': '[{"p":"com.android.dialer","n":"Telefon"},{"p":"uz.misol","n":"Misol"}]',
};

Future<ProviderContainer> _openPanel(WidgetTester tester, List<MethodCall> log) async {
  usePhoneView(tester);
  mockNative(_native, log);
  await tester.pumpWidget(ProviderScope(
    child: MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(onPressed: () => showAssistPanel(context), child: const Text('och')),
        ),
      ),
    ),
  ));
  final container = ProviderScope.containerOf(tester.element(find.text('och')));
  await tester.tap(find.text('och'));
  await tester.pumpAndSettle();
  return container;
}

Map<Object?, Object?> _args(List<MethodCall> log, String method) =>
    log.lastWhere((c) => c.method == method).arguments as Map<Object?, Object?>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('panel: eslatmalar bo\'limiga o\'tadi', (tester) async {
    final c = await _openPanel(tester, []);
    await tester.tap(find.text('Eslatma'));
    await tester.pumpAndSettle();
    expect(c.read(navProvider).app, MiniApp.notes);
  });

  testWidgets('panel: telefon ilovasini ochadi', (tester) async {
    final log = <MethodCall>[];
    await _openPanel(tester, log);
    await tester.tap(find.text('Telefon'));
    await tester.pumpAndSettle();
    expect(_args(log, 'launchApp')['pkg'], 'com.android.dialer');
  });

  testWidgets('panel: topilmagan ilova uchun xabar', (tester) async {
    await _openPanel(tester, []);
    await tester.tap(find.text('SMS'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ilovasi topilmadi'), findsOneWidget);
  });

  testWidgets('panel: tezkor ilova tanlanadi', (tester) async {
    final c = await _openPanel(tester, []);
    await tester.tap(find.text('Ilovalar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(UiStr.sQoshish));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Misol'));
    await tester.pumpAndSettle();
    expect(c.read(assistProvider).fav.map((e) => e.pkg), ['uz.misol']);
  });

  testWidgets('tugma panelni ochadi va sudralganda joyi saqlanadi', (tester) async {
    usePhoneView(tester);
    final log = <MethodCall>[];
    mockNative(_native, log);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        navigatorKey: key,
        builder: (context, child) => AssistHost(navigatorKey: key, child: child!),
        home: const Scaffold(),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.drag(find.byType(AnimatedOpacity), const Offset(-300, 0));
    await tester.pump(const Duration(milliseconds: 300));
    final saved = log
        .where((c) => c.method == 'astSet')
        .map((c) => jsonDecode((c.arguments as Map)['json'] as String) as Map)
        .where((m) => m.containsKey('side'));
    expect(saved.last['side'], 0);

    await tester.tap(find.byType(AnimatedOpacity));
    await tester.pumpAndSettle();
    expect(find.text(UiStr.sTugmaniYashirish), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
