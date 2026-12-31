import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/core/security/pin_hash.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/onboarding/lock_gate.dart';
import 'package:madeena_app/features/onboarding/pin_lock_screen.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('qulf ochiq sahifa ustini yopadi, qulf ochilganda forma saqlanib qoladi', (tester) async {
    usePhoneView(tester, height: 900);
    mockNative(const {'bioAvail': false, 'ksHas': true});
    final (sp, prefs) = await mockPrefs({'tracker-auth': PinHash.hash('1234')});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        unifiedStoreProvider.overrideWithValue(memStore(prefs)),
      ],
      child: MaterialApp(
        builder: (context, child) => LockGate(child: child!),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: TextField()),
            )),
            child: const Text('och'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('och'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'MAXFIY');
    final c = ProviderScope.containerOf(tester.element(find.byType(LockGate)));

    c.read(navProvider.notifier).setUnlocked(false);
    await tester.pumpAndSettle();
    expect(find.byType(PinLockScreen), findsOneWidget);
    expect(find.text('MAXFIY'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    c.read(navProvider.notifier).setUnlocked(true);
    await tester.pumpAndSettle();
    expect(find.byType(PinLockScreen), findsNothing);
    expect(find.text('MAXFIY'), findsOneWidget);
  });

  testWidgets('tasdiqlash rejimi: faqat to‘g‘ri PIN o‘tadi, biometriya so‘ralmaydi', (tester) async {
    usePhoneView(tester, height: 900);
    final log = <dynamic>[];
    mockNative(const {'bioAvail': true, 'ksHas': true});
    final (sp, prefs) = await mockPrefs({'tracker-auth': PinHash.hash('1234')});
    await tester.pumpWidget(harness(
      sp: sp,
      store: memStore(prefs),
      child: PinLockScreen(onVerified: () => log.add('ok')),
    ));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.fingerprint_rounded), findsNothing);

    Future<void> enter(String digits) async {
      for (final d in digits.split('')) {
        await tester.tap(find.text(d));
        await tester.pump();
      }
      for (var i = 0; i < 5; i++) {
        await tester.pump(Duration.zero);
      }
    }

    await enter('9999');
    expect(log, isEmpty);
    await enter('1234');
    expect(log, ['ok']);
  });
}
