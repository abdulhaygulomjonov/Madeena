import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';
import '../../core/utils/prayer_times.dart';
import '../home/home_screen.dart';

/// Bridges Flutter reminders and prayer live-notifications to Android native notifications (`Notif`, `Live`, `Store`).
class NotifService {
  final NativeChannel _native;
  final UnifiedStore _store;
  final PrefsStore _prefs;

  NotifService(this._native, this._store, this._prefs);

  Future<String> syncLivePrayerNotification({bool? enableOverride}) async {
    final enabled = enableOverride ?? _prefs.getBool('live-notif-on', defaultValue: true);
    if (enableOverride != null) {
      await _prefs.setBool('live-notif-on', enabled);
    }
    final pt = PrayerTimesCalculator.calculate(DateTime.now());
    final payload = jsonEncode({
      'on': enabled ? 1 : 0,
      'times': pt.toLiveList(),
    });
    return (await _native.liveSync(payload)) ?? 'off';
  }

  Future<void> syncAllNotifications() async {
    final now = DateTime.now();
    final list = <Map<String, dynamic>>[];

    await _store.ensureLoaded();

    // 1. Sana eslatmalari (asosiy ma'lumotdan: data['dates'])
    for (final r in (_store.getData('dates') as List?) ?? const []) {
      if (r is! Map) continue;
      final remindDays = (r['rd'] as num?)?.toInt();
      if (remindDays == null) continue;
      final dt = DateTime.tryParse('${r['d'] ?? ''}');
      if (dt == null) continue;
      final parts = ('${r['rt'] ?? '09:00'}').split(':');
      final fireAt = DateTime(
        dt.year,
        dt.month,
        dt.day,
        int.tryParse(parts[0]) ?? 9,
        parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
      ).subtract(Duration(days: remindDays));
      if (fireAt.isAfter(now)) {
        list.add({
          'id': 'date_${r['id']}',
          'ts': fireAt.millisecondsSinceEpoch,
          'ch': 'dates',
          'title': '${r['t'] ?? ''}',
          'body': remindDays == 0 ? 'Bugun' : '$remindDays kun qoldi',
        });
      }
    }

    // 2. Vazifa eslatmalari: Vazifalar va Timeline uchun yagona manba (`home-timeline`).
    //    Bugundan 7 kungacha, takrorlanishini hisobga olib; bugun bajarilganlari o'tkazib yuboriladi.
    try {
      final raw = _prefs.getString('home-timeline');
      if (raw != null && raw.isNotEmpty) {
        final items = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((e) => TimelineItem.fromJson(e.cast<String, dynamic>()));
        for (final it in items) {
          if (it.isPrayer || it.rem < 0) continue;
          final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(it.subtitle);
          if (m == null) continue;
          for (var k = 0; k <= 7; k++) {
            final day = DateTime(now.year, now.month, now.day + k);
            if (!it.runsOn(day)) continue;
            if (k == 0 && it.done) continue;
            final fireAt = DateTime(day.year, day.month, day.day, int.parse(m.group(1)!), int.parse(m.group(2)!))
                .subtract(Duration(minutes: it.rem));
            if (!fireAt.isAfter(now)) continue;
            final end = it.endTime;
            list.add({
              'id': 'tl_${it.id}_${TimelineItem.isoDay(day)}',
              'ts': fireAt.millisecondsSinceEpoch,
              'ch': 'tasks',
              'title': it.title,
              'body': it.rem == 0
                  ? 'Vaqti bo\'ldi · ${it.subtitle}${end.isEmpty ? '' : '–$end'}'
                  : '${it.rem} daqiqadan so\'ng · ${it.subtitle}${end.isEmpty ? '' : '–$end'}',
            });
          }
        }
      }
    } catch (_) {}

    await _native.notifSync(jsonEncode(list));
  }

  Future<bool> sendTestNotification() => _native.notifTest();
}

final notifServiceProvider = Provider<NotifService>((ref) {
  return NotifService(
    ref.watch(nativeChannelProvider),
    ref.watch(unifiedStoreProvider),
    ref.watch(prefsStoreProvider),
  );
});
