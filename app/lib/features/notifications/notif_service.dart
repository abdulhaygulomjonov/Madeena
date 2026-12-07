import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/native_bridge/native_channel.dart';
import '../../core/storage/app_db.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/utils/prayer_times.dart';

/// Bridges Flutter reminders, prayer live-notifications, and sound settings to Android native alarms (`Notif`, `Live`, `Store`).
class NotifService {
  final NativeChannel _native;
  final AppDb _db;
  final PrefsStore _prefs;

  NotifService(this._native, this._db, this._prefs);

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

    // 1. Dates reminders
    final d = await _db.db;
    final dates = await d.query('dates_items');
    for (final row in dates) {
      final remindDays = row['remind_days'] as int?;
      if (remindDays == null) continue;
      final dt = DateTime.tryParse(row['date_iso'] as String);
      if (dt == null) continue;
      final tm = (row['remind_time'] as String?) ?? '09:00';
      final parts = tm.split(':');
      final fireAt = DateTime(
        dt.year,
        dt.month,
        dt.day,
        int.tryParse(parts[0]) ?? 9,
        parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
      ).subtract(Duration(days: remindDays));
      if (fireAt.isAfter(now)) {
        list.add({
          'id': 'date_${row['id']}',
          'ts': fireAt.millisecondsSinceEpoch,
          'ch': 'dates',
          'title': row['title'] as String,
          'body': remindDays == 0 ? 'Bugun' : '$remindDays kun qoldi',
        });
      }
    }

    // 2. Tasks reminders
    final tasks = await d.query('tasks', where: 'done = 0');
    for (final row in tasks) {
      final tm = row['due_time'] as String?;
      if (tm == null || tm.isEmpty) continue;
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
          'id': 'task_${row['id']}',
          'ts': fireAt.millisecondsSinceEpoch,
          'ch': 'tasks',
          'title': 'Vazifa vaqti',
          'body': row['title'] as String,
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
    ref.watch(appDbProvider),
    ref.watch(prefsStoreProvider),
  );
});
