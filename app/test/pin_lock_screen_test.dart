import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_uz.dart';
import 'package:madeena_app/app/router.dart';
import 'package:madeena_app/core/security/pin_hash.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/onboarding/pin_lock_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_env.dart';

const _fails = 'g-pin-fails';
const _lock = 'g-pin-lock';
const _auth = 'tracker-auth';
const _confirm = 'Telefon qulfi bilan tasdiqlash';
const _locked = 'Ko’p xato urinish. Birozdan keyin qayta urining.';
const _recoveryPrompt = 'Bu qurilmada eski PIN ishlamaydi. Yangi PIN o’rnating.';

/// Keystore yo'q: ksSign `null` qaytaradi, shuning uchun PIN v2 xesh bo'lib saqlanadi.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<(ProviderContainer, SharedPreferences, PrefsStore)> pump(
    WidgetTester tester, {
    Map<String, Object> prefsInit = const {},
    bool setupMode = false,
    ValueChanged<String>? onPinSet,
    Map<String, Object?> native = const {'bioAvail': false, 'ksHas': true},
  }) async {
    usePhoneView(tester, height: 900);
    mockNative(native);
    final (sp, prefs) = await mockPrefs(prefsInit);
    await tester.pumpWidget(harness(
      sp: sp,
      store: memStore(prefs),
      child: PinLockScreen(setupMode: setupMode, onPinSet: onPinSet),
    ));
    final c = ProviderScope.containerOf(tester.element(find.byType(PinLockScreen)));
    c.read(navProvider.notifier).setUnlocked(false);
    await tester.pump();
    await tester.pump();
    return (c, sp, prefs);
  }

  Future<void> enter(WidgetTester tester, String digits) async {
    for (final d in digits.split('')) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    // PBKDF2, kanal javobi va prefs yozuvlari mikrotasklar orqali tugaydi.
    for (var i = 0; i < 5; i++) {
      await tester.pump(Duration.zero);
    }
  }

  testWidgets('to‘g‘ri PIN ilovani ochadi va xato hisobini tozalaydi', (tester) async {
    final (c, _, prefs) = await pump(tester, prefsInit: {_auth: PinHash.hash('1234'), _fails: '3'});
    await enter(tester, '1234');
    expect(c.read(navProvider).unlocked, isTrue);
    expect(prefs.getString(_fails), isNull);
  });

  testWidgets('noto‘g‘ri PIN: qulf saqlanadi, xato urinish yoziladi', (tester) async {
    final (c, _, prefs) = await pump(tester, prefsInit: {_auth: PinHash.hash('1234')});
    await enter(tester, '9999');
    expect(c.read(navProvider).unlocked, isFalse);
    expect(prefs.getString(_fails), '1');
    expect(prefs.getString(_lock), isNull);
  });

  testWidgets('5 ta xatodan keyin ~30 soniyalik blokirovka qo‘yiladi va to‘g‘ri PIN ham o‘tmaydi', (tester) async {
    final (c, _, prefs) = await pump(tester, prefsInit: {_auth: PinHash.hash('1234')});
    for (var i = 0; i < 5; i++) {
      await enter(tester, '0000');
    }
    expect(prefs.getString(_fails), '5');
    final until = int.parse(prefs.getString(_lock)!);
    final left = until - DateTime.now().millisecondsSinceEpoch;
    expect(left, inInclusiveRange(20000, 31000));
    expect(find.text(_locked), findsOneWidget);

    await enter(tester, '1234');
    expect(c.read(navProvider).unlocked, isFalse);
  });

  testWidgets('ilova qayta ochilganda faol blokirovka saqlanib qoladi', (tester) async {
    final until = DateTime.now().add(const Duration(minutes: 5)).millisecondsSinceEpoch;
    final (c, _, _) = await pump(tester, prefsInit: {
      _auth: PinHash.hash('1234'),
      _fails: '5',
      _lock: '$until',
    });
    expect(find.text(_locked), findsOneWidget);
    await enter(tester, '1234');
    expect(c.read(navProvider).unlocked, isFalse);
  });

  testWidgets('muddati o‘tgan blokirovka PIN kiritishga xalaqit bermaydi', (tester) async {
    final past = DateTime.now().subtract(const Duration(minutes: 1)).millisecondsSinceEpoch;
    final (c, _, _) = await pump(tester, prefsInit: {
      _auth: PinHash.hash('1234'),
      _fails: '5',
      _lock: '$past',
    });
    expect(find.text(_locked), findsNothing);
    await enter(tester, '1234');
    expect(c.read(navProvider).unlocked, isTrue);
  });

  testWidgets('o‘chirish tugmasi oxirgi raqamni olib tashlaydi', (tester) async {
    final (c, _, _) = await pump(tester, prefsInit: {_auth: PinHash.hash('1345')});
    await enter(tester, '12');
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.pump();
    await enter(tester, '345');
    expect(c.read(navProvider).unlocked, isTrue);
  });

  testWidgets('eski ochiq PIN birinchi kirishda xeshga almashtiriladi', (tester) async {
    final (c, _, prefs) = await pump(tester, prefsInit: {_auth: '1234'});
    await enter(tester, '1234');
    expect(c.read(navProvider).unlocked, isTrue);
    final stored = prefs.getString(_auth)!;
    expect(PinHash.isHashed(stored), isTrue);
    expect(stored.contains('1234'), isFalse);
  });

  testWidgets('o‘rnatish: ikki marta bir xil PIN -> onPinSet chaqiriladi', (tester) async {
    String? got;
    final (c, _, _) = await pump(tester, setupMode: true, onPinSet: (p) => got = p);
    expect(find.text(StringsUz.pinSetupTitle), findsOneWidget);
    await enter(tester, '4321');
    expect(find.text('PINni tasdiqlang'), findsOneWidget);
    await enter(tester, '4321');
    expect(got, '4321');
    expect(c.read(navProvider).unlocked, isTrue);
  });

  testWidgets('o‘rnatish: tasdiqlash mos kelmasa boshidan boshlanadi', (tester) async {
    String? got;
    final (c, _, _) = await pump(tester, setupMode: true, onPinSet: (p) => got = p);
    await enter(tester, '4321');
    await enter(tester, '4322');
    expect(got, isNull);
    expect(c.read(navProvider).unlocked, isFalse);
    expect(find.text(StringsUz.pinSetupTitle), findsOneWidget);
  });

  testWidgets('Keystore kaliti yo‘q (yangi telefon): eski PIN o‘rniga yangisi so‘raladi', (tester) async {
    final (c, _, prefs) = await pump(
      tester,
      prefsInit: {_auth: 'v3\$20000\$AAAA\$BBBB'},
      native: const {'bioAvail': false, 'ksHas': false, 'devAuth': 'ok'},
    );
    expect(find.text(_recoveryPrompt), findsNothing);
    await tester.tap(find.text(_confirm));
    await tester.pump();
    expect(find.text(_recoveryPrompt), findsOneWidget);
    await enter(tester, '1111');
    await enter(tester, '1111');
    expect(c.read(navProvider).unlocked, isTrue);
    final stored = prefs.getString(_auth)!;
    expect(stored.startsWith('v3\$20000\$AAAA'), isFalse);
    expect(await PinHash.check('1111', stored, (_) async => null), isTrue);
  });

  testWidgets('tiklash: telefon qulfi tasdiqlanmasa PIN almashmaydi', (tester) async {
    const bound = 'v3\$20000\$AAAA\$BBBB';
    final (c, _, prefs) = await pump(
      tester,
      prefsInit: {_auth: bound},
      native: const {'bioAvail': false, 'ksHas': false, 'devAuth': 'fail'},
    );
    await tester.tap(find.text(_confirm));
    await tester.pump();
    await enter(tester, '1111');
    await enter(tester, '1111');
    expect(c.read(navProvider).unlocked, isFalse);
    expect(prefs.getString(_auth), bound);
  });

  testWidgets('Keystore holati noma‘lum (xato): PIN o‘chirilmaydi va tiklash rejimi yoqilmaydi', (tester) async {
    const bound = 'v3\$20000\$AAAA\$BBBB';
    final (_, _, prefs) = await pump(
      tester,
      prefsInit: {_auth: bound},
      native: const {'bioAvail': false}, // ksHas -> null
    );
    expect(find.text(_recoveryPrompt), findsNothing);
    expect(find.text(StringsUz.pinUnlockPrompt), findsOneWidget);
    expect(prefs.getString(_auth), bound);
  });
}
