import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/app.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/app/theme/app_tokens.dart';
import 'package:madeena_app/core/storage/app_db.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/user_error.dart';
import 'package:madeena_app/core/widgets/bottom_nav.dart';
import 'package:madeena_app/core/widgets/tappable.dart';

import 'helpers/test_env.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (max(x, y) + 0.05) / (min(x, y) + 0.05);
}

void main() {
  group('userError', () {
    test('texnik javob foydalanuvchiga chiqmaydi', () {
      expect(userError(Exception('Google xatosi 500: {"error":1}')), UiStr.errServer);
      expect(userError(Exception('Google xatosi 401: {}')), UiStr.errAuth);
      expect(userError(Exception('INVALID_ID_TOKEN')), UiStr.errUnknown);
      expect(userError(StateError('x')), UiStr.errUnknown);
      expect(userError(TimeoutException('t')), UiStr.errNet);
    });

    test('o‘zimizning tushunarli matnlar saqlanadi', () {
      expect(userError(Exception('Kod muddati tugagan')), 'Kod muddati tugagan');
    });
  });

  test('asosiy ranglar kontrasti', () {
    for (final t in const [AppTokens.light, AppTokens.dark]) {
      for (final bg in [t.bg, t.card]) {
        expect(_contrast(t.tx, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.mu, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.ac, bg), greaterThanOrEqualTo(4.5));
        expect(_contrast(t.gold, bg), greaterThanOrEqualTo(3));
      }
      expect(_contrast(t.onAc, t.ac), greaterThanOrEqualTo(4.5));
    }
  });

  testWidgets('Tappable bosiladi va tugma sifatida o‘qiladi', (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: Tappable(label: 'Sinov', onTap: () => taps++, child: const SizedBox(width: 48, height: 48)),
      ),
    ));
    await tester.tap(find.byType(Tappable));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(find.bySemanticsLabel('Sinov'), findsOneWidget);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('minTap: kichik tugmaning bosish maydoni 48x48', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: Tappable(minTap: true, onTap: () => taps++, child: const SizedBox(width: 20, height: 20)),
      ),
    ));
    expect(tester.getSize(find.byType(Tappable)), const Size(48, 48));
    await tester.tapAt(tester.getCenter(find.byType(Tappable)) + const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  for (final size in const [Size(320, 640), Size(360, 800), Size(412, 915)]) {
    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('asosiy bo‘limlar ${size.width.toInt()}x${size.height.toInt()}, shrift ${scale}x', (tester) async {
        final (sp, _) = await mockPrefs();
        mockNative();
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(sp),
            appDbProvider.overrideWithValue(FakeAppDb()),
          ],
          child: const MadeenaApp(),
        ));
        await tester.pump(const Duration(seconds: 3));
        expect(tester.takeException(), isNull);

        final nav = ProviderScope.containerOf(tester.element(find.byType(AppBottomNav))).read(navProvider.notifier);
        // Hamma bo'lim tekshiriladi: yiqilganlari bitta ro'yxatda ko'rinadi.
        final bad = <String>[];
        for (final tab in MainTab.values) {
          nav.showTab(tab);
          await tester.pump(const Duration(seconds: 1));
          final error = tester.takeException();
          if (error != null) bad.add('$tab: $error');
        }
        expect(bad, isEmpty);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 5));
      });
    }
  }
}
