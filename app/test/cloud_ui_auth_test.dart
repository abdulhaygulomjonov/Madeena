import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/app/l10n/strings_ui.dart';
import 'package:madeena_app/core/cloud/cloud_sync_service.dart';
import 'package:madeena_app/core/cloud/google_auth_service.dart';
import 'package:madeena_app/core/cloud/sync_models.dart';
import 'package:madeena_app/core/cloud/sync_status_bar.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/core/storage/unified_store.dart';
import 'package:madeena_app/features/promo/promo_dialog.dart';
import 'package:madeena_app/features/promo/promo_service.dart';

import 'helpers/test_env.dart';

class _FakeSync extends StateNotifier<SyncStatusState> implements CloudSyncService {
  _FakeSync(super.state);
  int retries = 0;

  @override
  Future<void> syncAll({bool interactive = false}) async => retries++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePromo implements PromoService {
  @override
  Future<PromoReward> redeem(String rawCode) async {
    if (rawCode == 'XATO') throw Exception('Kod topilmadi');
    return const PromoReward(stars: 50);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sinxron belgisi: mehmonda yashirin, xatoda qayta urinadi', (tester) async {
    Future<_FakeSync> open(SyncStatusState state) async {
      final fake = _FakeSync(state);
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [cloudSyncProvider.overrideWith((ref) => fake)],
        child: const MaterialApp(home: Scaffold(body: SyncStatusPill())),
      ));
      return fake;
    }

    await open(const SyncStatusState());
    expect(find.byType(Icon), findsNothing);

    final fake = await open(const SyncStatusState(linked: true, phase: SyncPhase.error));
    await tester.tap(find.text('Xato, qayta urinish'));
    await tester.pump();
    expect(fake.retries, 1);
  });

  testWidgets('promo oynasi: bo\'sh kod, xato va muvaffaqiyat', (tester) async {
    usePhoneView(tester);
    mockNative();
    final (sp, prefs) = await mockPrefs();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        unifiedStoreProvider.overrideWithValue(memStore(prefs)),
        promoServiceProvider.overrideWithValue(_FakePromo()),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) =>
                TextButton(onPressed: () => showPromoDialog(context, ref), child: const Text('och')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('och'));
    await tester.pumpAndSettle();

    Future<void> submit(String code) async {
      await tester.enterText(find.byType(TextField), code);
      await tester.tap(find.text(UiStr.sFaollashtirish));
      await tester.pumpAndSettle();
    }

    await submit('');
    expect(find.text('Kodni kiriting'), findsOneWidget);
    await submit('XATO');
    expect(find.text('Kod topilmadi'), findsOneWidget);
    await submit('SOVGA');
    expect(find.textContaining('★ 50 yulduz'), findsOneWidget);
  });

  test('Google auth: token olinadi, keshlanadi va chiqishda tozalanadi', () async {
    final log = <MethodCall>[];
    mockNative(const {}, log);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('uz.sanalar.app/native_events'),
      MockStreamHandler.inline(
        onListen: (_, events) => events.success({'type': 'gTok', 'ok': true, 'token': 'abc', 'expiresSec': 3600}),
      ),
    );
    final (_, prefs) = await mockPrefs({'g-email': 'a@b.uz', 'g-name': 'Ali'});
    final auth = GoogleAuthService(NativeChannel(), prefs);
    addTearDown(auth.dispose);

    expect(await auth.obtainToken(), 'abc');
    expect(await auth.obtainToken(), 'abc');
    expect(log.where((c) => c.method == 'gAuth'), hasLength(1));
    expect(auth.hasValidToken, isTrue);

    await auth.signOut();
    expect(auth.hasValidToken, isFalse);
    expect(prefs.getString('g-email'), isNull);
    expect(prefs.getString('g-owner'), 'a@b.uz');
  });
}
