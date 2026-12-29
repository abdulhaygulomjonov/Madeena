import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:madeena_app/core/cloud/drive_sync.dart';
import 'package:madeena_app/core/cloud/sync_data_probe.dart';
import 'package:madeena_app/core/cloud/sync_merge.dart';

Map<String, dynamic> _emptyPack({Map<String, dynamic>? prefs, Map<String, dynamic>? zk}) => {
      'data': {
        'tb': {'tables': []},
        'tasks': [],
        'dates': [],
        'blocks': [],
        'acts': [],
        'daily': [],
        'lib': [],
        'log': {},
        'bdone': {},
        'sn': {'i': [], 'd': {}, 'fz': 0},
        'zk': zk ??
            {
              'sel': 1,
              'items': [
                {'id': 1, 'n': 'Zikr', 't': 33, 'c': 0, 'r': 0, 'tot': 0}
              ],
              'day': {},
            },
      },
      'ls': <String, dynamic>{},
      'x': {
        'prefs': prefs ?? <String, dynamic>{},
        'avatar': null,
        'native': <String, dynamic>{},
      },
    };

String _default5PrayersJson({bool doneOne = false}) => jsonEncode([
      {'id': 'p_fajr', 'section': 'fajr', 'title': 'Bomdod', 'subtitle': '05:30', 'isPrayer': true, 'done': doneOne},
      {'id': 'p_dhuhr', 'section': 'dhuhr', 'title': 'Peshin', 'subtitle': '12:30', 'isPrayer': true, 'done': false},
      {'id': 'p_asr', 'section': 'asr', 'title': 'Asr', 'subtitle': '15:30', 'isPrayer': true, 'done': false},
      {'id': 'p_maghrib', 'section': 'maghrib', 'title': 'Shom', 'subtitle': '17:30', 'isPrayer': true, 'done': false},
      {'id': 'p_isha', 'section': 'isha', 'title': 'Xufton', 'subtitle': '19:00', 'isPrayer': true, 'done': false},
    ]);

void main() {
  group('1-bosqich: barcha manbalarni aniqlash', () {
    test('standart 5 namoz va bo‘sh zikr ma‘lumot hisoblanmaydi', () {
      final pack = _emptyPack(prefs: {'home-timeline': _default5PrayersJson()});
      expect(SyncDataProbe.hasUserData(pack), isFalse);
      expect(SyncDataProbe.summarize(pack).timelineCustom, 0);
    });

    test('bajarilgan namoz yoki qo‘shimcha jadval bandi ma‘lumot hisoblanadi', () {
      final checked = _emptyPack(prefs: {'home-timeline': _default5PrayersJson(doneOne: true)});
      expect(SyncDataProbe.hasUserData(checked), isTrue);

      final customTimeline = _emptyPack(
        prefs: {
          'home-timeline': jsonEncode([
            {'id': 'c1', 'section': 'fajr', 'title': 'Kitob o‘qish', 'subtitle': '06:00', 'isPrayer': false, 'done': false},
          ])
        },
      );
      expect(SyncDataProbe.hasUserData(customTimeline), isTrue);
      expect(SyncDataProbe.summarize(customTimeline).timelineCustom, 1);
    });

    test('fokus (nd-v1), zikr (zk-total), eslatma (nd-memos) ma‘lumot hisoblanadi', () {
      final focusPack = _emptyPack(
        prefs: {
          'nd-v1': jsonEncode({'ses': [{'t': 1000, 'm': 25}]})
        },
      );
      expect(SyncDataProbe.hasUserData(focusPack), isTrue);

      final zikrPack = _emptyPack(prefs: {'zk-total': '99'});
      expect(SyncDataProbe.hasUserData(zikrPack), isTrue);

      final memoPack = _emptyPack(
        prefs: {
          'nd-memos': jsonEncode([{'id': 'm1', 't': 'Salom'}])
        },
      );
      expect(SyncDataProbe.hasUserData(memoPack), isTrue);
    });

    test('unsafePull faqat jadval/fokus/zikr/eslatma bo‘lgan mehmonni himoya qiladi', () {
      final guestTimelineOnly = _emptyPack(
        prefs: {
          'home-timeline': jsonEncode([
            {'id': 'c1', 'section': 'fajr', 'title': 'Dars', 'subtitle': '07:00', 'isPrayer': false},
          ])
        },
      );
      final emptyCloud = _emptyPack();
      expect(DriveSyncService.unsafePull(guestTimelineOnly, emptyCloud), isNotNull);

      final guestZikrOnly = _emptyPack(prefs: {'zk-total': '33'});
      expect(DriveSyncService.unsafePull(guestZikrOnly, emptyCloud), isNotNull);

      final guestFocusOnly = _emptyPack(prefs: {'nd-v1': jsonEncode({'ses': [{'t': 1000, 'm': 10}]})});
      expect(DriveSyncService.unsafePull(guestFocusOnly, emptyCloud), isNotNull);

      final guestMemoOnly = _emptyPack(prefs: {'nd-memos': jsonEncode([{'id': 'm1'}])});
      expect(DriveSyncService.unsafePull(guestMemoOnly, emptyCloud), isNotNull);
    });
  });

  test('yangi o‘rnatishdagi avtomatik fokus qiymatlari ma‘lumot emas', () {
    final fresh = _emptyPack(prefs: {
      'nd-v1': jsonEncode({'nx': 3}),
      'nd-shop': jsonEncode({'own': ['c:h1', 'i:0']}),
    });
    expect(SyncDataProbe.hasUserData(fresh), isFalse);
  });

  test('birlashtirish ikkala telefonning seans va vazifalarini saqlaydi', () {
    Map<String, dynamic> pack(int t, String id) => _emptyPack(prefs: {
          'nd-v1': jsonEncode({
            'ses': [{'t': t, 'm': 25}],
            'tasks': [{'id': id, 'n': id}],
          }),
        });
    final merged = SyncMerge.mergeEnvelopes(pack(2000, 'a'), pack(1000, 'b'));
    final nd = jsonDecode(merged['x']['prefs']['nd-v1'] as String) as Map;
    expect((nd['ses'] as List).map((e) => e['t']), [1000, 2000]);
    expect((nd['tasks'] as List).length, 2);
  });

  test('boshqa akkaunt: faqat telefonda ma‘lumot bo‘lsa so‘raladi', () {
    final full = _emptyPack(prefs: {'zk-total': '5'});
    expect(DriveSyncService.needsSwitchConfirm('a@x.uz', 'b@x.uz', full), isTrue);
    expect(DriveSyncService.needsSwitchConfirm('a@x.uz', 'A@x.uz', full), isFalse);
    expect(DriveSyncService.needsSwitchConfirm('', 'b@x.uz', full), isFalse);
    expect(DriveSyncService.needsSwitchConfirm('a@x.uz', 'b@x.uz', _emptyPack()), isFalse);
  });
}
