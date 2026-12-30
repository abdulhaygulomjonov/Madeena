import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/drive_sync.dart';
import 'package:madeena_app/core/native_bridge/native_channel.dart';
import 'package:madeena_app/core/storage/prefs_store.dart';

import 'helpers/test_env.dart';

Map<String, dynamic> _pack({List tables = const [], List tasks = const []}) => {
      'data': {
        'tb': {'tables': tables},
        'tasks': tasks,
        'dates': [],
      },
    };

List _tables(int rows) => [
      {'rows': List.generate(rows, (i) => i)},
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<DriveSyncService> make(Map<String, Object> init) async {
    mockNative();
    final (_, prefs) = await mockPrefs(init);
    final svc = DriveSyncService(NativeChannel(), prefs, memStore(prefs), () {});
    addTearDown(svc.dispose);
    return svc;
  }

  group('boshlang‘ich holat', () {
    test('akkaunt yo‘q: ulanmagan, kutilayotgan o‘zgarish yo‘q', () async {
      final s = await make({PrefsKeys.gDriveMeta: '1'});
      expect(s.state.linked, isFalse);
      expect(s.state.pending, isFalse);
      expect(s.state.busy, isFalse);
      expect(s.state.conflict, isNull);
    });

    test('akkaunt bor va yuborilmagan o‘zgarish belgisi bor -> pending', () async {
      final s = await make({PrefsKeys.gEmail: 'ali@example.com', PrefsKeys.gDriveMeta: '1'});
      expect(s.state.linked, isTrue);
      expect(s.state.email, 'ali@example.com');
      expect(s.state.pending, isTrue);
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
        expect(DriveSyncService.gSkip(k), isTrue, reason: k);
      }
    });

    test('foydalanuvchi ma‘lumotlari yuboriladi', () {
      for (final k in ['home-timeline', 'nd-v1', 'tracker-prefs', 'tb-asc', 'prayer-notif-on']) {
        expect(DriveSyncService.gSkip(k), isFalse, reason: k);
      }
    });
  });

  group('unsafeShrink: xabar matnlari', () {
    test('Drive bo‘sh yoki yo‘q bo‘lsa xavf yo‘q', () {
      expect(DriveSyncService.unsafeShrink(_pack(), null), isNull);
      expect(DriveSyncService.unsafeShrink(_pack(), _pack()), isNull);
      expect(DriveSyncService.unsafeShrink(_pack(tables: _tables(3)), _pack()), isNull);
    });

    test('telefon butunlay bo‘sh, Drive to‘la', () {
      expect(
        DriveSyncService.unsafeShrink(_pack(), _pack(tables: _tables(3))),
        'Telefondagi nusxa bo’sh, Google’da esa ma’lumot bor.',
      );
    });

    test('telefonda jadval qolmagan (vazifa bor)', () {
      expect(
        DriveSyncService.unsafeShrink(_pack(tasks: [1]), _pack(tables: _tables(3))),
        'Telefonda birorta ham jadval qolmagan.',
      );
    });

    test('qatorlar yarmidan ko‘p kamaysa hisob ko‘rsatiladi; chegarada ruxsat', () {
      expect(
        DriveSyncService.unsafeShrink(_pack(tables: _tables(5)), _pack(tables: _tables(30))),
        'Jadval qatorlari 30 tadan 5 taga kamaygan.',
      );
      expect(DriveSyncService.unsafeShrink(_pack(tables: _tables(15)), _pack(tables: _tables(30))), isNull);
      // 20 qatorgacha bo‘lgan kichik jadvallar uchun himoya yoqilmaydi.
      expect(DriveSyncService.unsafeShrink(_pack(tables: _tables(1)), _pack(tables: _tables(20))), isNull);
    });
  });

  test('unsafePull: bo‘sh yoki keskin kichraygan Google nusxasi so‘roqsiz olinmaydi', () {
    expect(DriveSyncService.unsafePull(_pack(tables: _tables(30)), _pack()), isNotNull);
    expect(DriveSyncService.unsafePull(_pack(tables: _tables(30)), _pack(tables: _tables(5))), isNotNull);
    expect(DriveSyncService.unsafePull(_pack(tables: _tables(30)), _pack(tables: _tables(28))), isNull);
    expect(DriveSyncService.unsafePull(_pack(), _pack(tables: _tables(30))), isNull);
  });

  group('DriveSyncState', () {
    test('copyWith conflictni saqlaydi va clearConflict bilan tozalaydi', () {
      const c = DriveConflictInfo(fileId: 'f', remoteEnvelope: {}, remoteModified: 't');
      final s = const DriveSyncState(email: 'a@b.c').copyWith(conflict: c, busy: true);
      expect(s.conflict, same(c));
      expect(s.copyWith(status: 'x').conflict, same(c));
      expect(s.copyWith(clearConflict: true).conflict, isNull);
      expect(s.copyWith(clearConflict: true).busy, isTrue);
    });
  });

  test('signOut: akkaunt kalitlari o‘chadi, holat ulanmagan bo‘ladi', () async {
    mockNative();
    final (_, prefs) = await mockPrefs({
      PrefsKeys.gEmail: 'ali@example.com',
      PrefsKeys.gName: 'Ali',
      'g-su': '5',
      'g-bu': '5',
      PrefsKeys.gDriveMeta: '1',
      'nd-v1': '{}',
    });
    final svc = DriveSyncService(NativeChannel(), prefs, memStore(prefs), () {});
    addTearDown(svc.dispose);
    expect(svc.state.linked, isTrue);

    await svc.signOut();
    expect(svc.state.linked, isFalse);
    expect(svc.state.status, 'Akkaunt uzildi');
    for (final k in [PrefsKeys.gEmail, PrefsKeys.gName, 'g-su', 'g-bu', PrefsKeys.gDriveMeta]) {
      expect(prefs.getString(k), isNull, reason: k);
    }
    expect(prefs.getString('nd-v1'), '{}', reason: 'foydalanuvchi ma‘lumoti tegilmaydi');
  });
}
