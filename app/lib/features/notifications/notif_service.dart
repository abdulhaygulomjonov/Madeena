import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/storage/unified_store.dart';
import '../../core/utils/prayer_times.dart';

/// Bridges Flutter reminders, prayer live-notifications, and sound settings to Android native alarms (`Notif`, `Live`, `Store`).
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
    String two(int v) => v.toString().padLeft(2, '0');
    final todayIso = '${now.year.toString().padLeft(4, '0')}-${two(now.month)}-${two(now.day)}';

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

    // 2. Vazifa eslatmalari (data['tasks']: bajarilmagan, boshlanish vaqti bor, bugun)
    for (final r in (_store.getData('tasks') as List?) ?? const []) {
      if (r is! Map || r['x'] == true) continue;
      final tm = '${r['s'] ?? ''}';
      if (tm.isEmpty) continue;
      final due = '${r['d'] ?? ''}';
      if (due.isNotEmpty && due != todayIso) continue;
      final parts = tm.split(':');
      final fireAt = DateTime(
        now.year,
        now.month,
        now.day,
        int.tryParse(parts[0]) ?? 9,
        parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
      );
      if (fireAt.isAfter(now)) {
        list.add({
          'id': 'task_${r['id']}',
          'ts': fireAt.millisecondsSinceEpoch,
          'ch': 'tasks',
          'title': 'Vazifa vaqti',
          'body': '${r['t'] ?? ''}',
        });
      }
    }

    await _native.notifSync(jsonEncode(list));
  }

  Future<bool> sendTestNotification() => _native.notifTest();

  Future<Map<String, dynamic>> getSoundInfo() async {
    final raw = await _native.soundInfo();
    if (raw == null || raw.isEmpty) return {'has': false, 'name': ''};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> setVolume(int vol) async {
    await _native.soundCfg(jsonEncode({'vol': vol.clamp(0, 100)}));
  }
}

final notifServiceProvider = Provider<NotifService>((ref) {
  return NotifService(
    ref.watch(nativeChannelProvider),
    ref.watch(unifiedStoreProvider),
    ref.watch(prefsStoreProvider),
  );
});
