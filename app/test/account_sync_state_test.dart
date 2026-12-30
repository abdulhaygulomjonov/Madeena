import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/account_sync.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AccountSyncService> make(Map<String, Object> init) async {
    mockNative();
    final (_, prefs) = await mockPrefs(init);
    final svc = AccountSyncService(NativeChannel(), prefs, memStore(prefs), () {});
    addTearDown(svc.dispose);
    return svc;
  }

  group('boshlang‘ich holat', () {
    test('akkaunt yo‘q: ulanmagan', () async {
      final s = await make({PrefsKeys.gDirtyMeta: '1'});
      expect(s.state.linked, isFalse);
      expect(s.state.busy, isFalse);
    });

    test('akkaunt bor -> ulangan', () async {
      final s = await make({PrefsKeys.gEmail: 'ali@example.com', PrefsKeys.gDirtyMeta: '1'});
      expect(s.state.linked, isTrue);
      expect(s.state.email, 'ali@example.com');
    });

    test('ko‘rsatiladigan ism: maxsus ism > Google ismi > emaildan', () async {
      final a = await make({PrefsKeys.gEmail: 'ali@example.com', PrefsKeys.gName: 'Ali V', PrefsKeys.gCname: 'Aliboy'});
      expect(a.state.displayName, 'Aliboy');
      final b = await make({PrefsKeys.gEmail: 'ali@example.com', PrefsKeys.gName: 'Ali V'});
      expect(b.state.displayName, 'Ali V');
      final c = await make({PrefsKeys.gEmail: 'ali@example.com'});
      expect(c.state.displayName, 'Ali');
    });
  });

  group('gSkip: Drive nusxasiga kirmaydigan kalitlar', () {
    test('akkaunt, PIN va ichki belgilar yuborilmaydi', () {
      for (final k in ['g-email', 'g-su', 'tracker-auth', 'tracker-bio', 'tracker-lkfail', 'tracker-v1', 'sanalar-gz', 'perm-gate', 'drive-write-enabled']) {
        expect(AccountSyncService.gSkip(k), isTrue, reason: k);
      }
    });

    test('foydalanuvchi ma‘lumotlari yuboriladi', () {
      for (final k in ['home-timeline', 'nd-v1', 'tracker-prefs', 'tb-asc', 'prayer-notif-on']) {
        expect(AccountSyncService.gSkip(k), isFalse, reason: k);
      }
    });
  });

  test('signOut: akkaunt kalitlari o‘chadi, holat ulanmagan bo‘ladi', () async {
    mockNative();
    final (_, prefs) = await mockPrefs({
      PrefsKeys.gEmail: 'ali@example.com',
      PrefsKeys.gName: 'Ali',
      'g-su': '5',
      'g-bu': '5',
      PrefsKeys.gDirtyMeta: '1',
      'nd-v1': '{}',
    });
    final svc = AccountSyncService(NativeChannel(), prefs, memStore(prefs), () {});
    addTearDown(svc.dispose);
    expect(svc.state.linked, isTrue);

    await svc.signOut();
    expect(svc.state.linked, isFalse);
    expect(svc.state.status, 'Akkaunt uzildi');
    for (final k in [PrefsKeys.gEmail, PrefsKeys.gName, 'g-su', 'g-bu', PrefsKeys.gDirtyMeta]) {
      expect(prefs.getString(k), isNull, reason: k);
    }
    expect(prefs.getString('nd-v1'), '{}', reason: 'foydalanuvchi ma‘lumoti tegilmaydi');
  });
}
