import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/account_sync.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';
import 'package:madeena_app/features/settings/profile_screen.dart';

import 'helpers/test_env.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ProfileData', () {
    test('fullName: ism va familiyani birlashtiradi, ortiqcha bo‘sh joyni olib tashlaydi', () {
      expect(const ProfileData(name: 'Ali', surname: 'Valiyev').fullName, 'Ali Valiyev');
      expect(const ProfileData(name: 'Ali').fullName, 'Ali');
      expect(const ProfileData(surname: 'Valiyev').fullName, 'Valiyev');
      expect(const ProfileData().fullName, '');
    });

    test('copyWith faqat berilgan maydonni almashtiradi', () {
      const p = ProfileData(name: 'Ali', surname: 'Valiyev', avatarPath: '/a.jpg');
      final q = p.copyWith(name: 'Vali');
      expect(q.name, 'Vali');
      expect(q.surname, 'Valiyev');
      expect(q.avatarPath, '/a.jpg');
    });
  });

  group('ProfileNotifier', () {
    test('prefsdagi saqlangan profil boshlang‘ich holat bo‘ladi', () async {
      final (_, prefs) = await mockPrefs({
        PrefsKeys.pName: 'Ali',
        PrefsKeys.pSurname: 'Valiyev',
        PrefsKeys.pAvatar: '/x.jpg',
      });
      final n = ProfileNotifier(prefs);
      expect(n.debugState.name, 'Ali');
      expect(n.debugState.surname, 'Valiyev');
      expect(n.debugState.avatarPath, '/x.jpg');
    });

    test('bo‘sh prefsda profil bo‘sh', () async {
      final (_, prefs) = await mockPrefs();
      final n = ProfileNotifier(prefs);
      expect(n.debugState.fullName, '');
      expect(n.debugState.avatarPath, '');
    });

    test('setNames: bo‘sh joylar kesiladi, holat va prefs yangilanadi', () async {
      final (_, prefs) = await mockPrefs();
      final n = ProfileNotifier(prefs);
      await n.setNames('  Ali ', ' Valiyev  ');
      expect(n.debugState.name, 'Ali');
      expect(n.debugState.surname, 'Valiyev');
      expect(prefs.getString(PrefsKeys.pName), 'Ali');
      expect(prefs.getString(PrefsKeys.pSurname), 'Valiyev');

      // Yangi notifier shu qiymatlarni o‘qiydi (ilova qayta ochilganda).
      expect(ProfileNotifier(prefs).debugState.fullName, 'Ali Valiyev');
    });

    test('removeAvatar: yo‘lni prefsdan va holatdan olib tashlaydi (fayl bo‘lmasa ham yiqilmaydi)', () async {
      final (_, prefs) = await mockPrefs({PrefsKeys.pAvatar: '/yo‘q/fayl.jpg'});
      final n = ProfileNotifier(prefs);
      expect(n.debugState.avatarPath, isNotEmpty);
      await n.removeAvatar();
      expect(n.debugState.avatarPath, '');
      expect(prefs.getString(PrefsKeys.pAvatar), isNull);
    });
  });

  group('displayNameFor: profil → Google → Guest', () {
    const linked = AccountSyncState(email: 'ali@example.com', displayName: 'Ali Google');
    const guest = AccountSyncState();

    test('profil ismi birinchi o‘rinda', () {
      expect(displayNameFor(const ProfileData(name: 'Ali', surname: 'V'), linked), 'Ali V');
    });

    test('profil bo‘sh bo‘lsa Google ismi', () {
      expect(displayNameFor(const ProfileData(), linked), 'Ali Google');
    });

    test('Google ulangan, lekin ismi bo‘sh bo‘lsa Guest', () {
      expect(displayNameFor(const ProfileData(), const AccountSyncState(email: 'a@b.c')), 'Guest');
    });

    test('ulanmagan bo‘lsa Guest', () {
      expect(displayNameFor(const ProfileData(), guest), 'Guest');
      // Ulanmagan holatda eski displayName e'tiborga olinmaydi.
      expect(displayNameFor(const ProfileData(), const AccountSyncState(displayName: 'Eski')), 'Guest');
    });
  });

  group('PrefsNotifier (sozlamalar)', () {
    test('setTheme tanlangan mavzuni saqlaydi va qayta yuklanganda tiklaydi', () async {
      final (_, prefs) = await mockPrefs();
      final n = PrefsNotifier(prefs);
      expect(n.debugState.theme, const UserPrefs().theme);

      await n.setTheme('dark');
      expect(n.debugState.theme, 'dark');
      expect(prefs.loadPrefs().theme, 'dark');
      expect(PrefsNotifier(prefs).debugState.theme, 'dark');
    });

    test('buzilgan sozlamalar JSON bo‘lsa standart qiymatlar qaytadi', () async {
      final (_, prefs) = await mockPrefs({PrefsKeys.prefs: '{buzuq'});
      expect(prefs.loadPrefs().toJson(), const UserPrefs().toJson());
    });
  });
}
